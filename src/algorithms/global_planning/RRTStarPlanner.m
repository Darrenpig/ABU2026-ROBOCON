classdef RRTStarPlanner < PathPlannerInterface
    %RRTSTARPLANNER RRT*路径规划算法实现
    %   基于RRT*算法的全局路径规划器，适用于ABU2026比赛
    %   支持动态重连接和路径优化
    
    properties
        maxIterations       % 最大迭代次数
        stepSize           % 步长 (米)
        goalBias           % 目标偏置概率
        goalTolerance      % 目标容差 (米)
        rewireRadius       % 重连接半径 (米)
        maxRewireNodes     % 最大重连接节点数
        smoothPath         % 是否平滑路径
        tree               % RRT树结构
        goalNode           % 目标节点
        bestPath           % 当前最佳路径
        bestCost           % 当前最佳代价
        currentIteration   % 当前迭代次数
        samplingBounds     % 采样边界 [xmin, xmax, ymin, ymax]
    end
    
    properties (Constant)
        GAMMA_RRT_STAR = 2^(1+1/2) * (1+1/2)^(1/2); % RRT*常数
    end
    
    methods
        function obj = RRTStarPlanner(varargin)
            %RRTSTARPLANNER 构造函数
            % 输入:
            %   varargin - 可选参数对
            %     'maxIterations' - 最大迭代次数 (默认5000)
            %     'stepSize' - 步长 (默认0.1m)
            %     'goalBias' - 目标偏置 (默认0.1)
            %     'goalTolerance' - 目标容差 (默认0.05m)
            %     'rewireRadius' - 重连接半径 (默认0.3m)
            %     'maxRewireNodes' - 最大重连接节点数 (默认10)
            %     'smoothPath' - 是否平滑路径 (默认true)
            
            % 调用父类构造函数
            obj@PathPlannerInterface();
            
            % 解析输入参数
            p = inputParser;
            addParameter(p, 'maxIterations', 5000, @isnumeric);
            addParameter(p, 'stepSize', 0.1, @isnumeric);
            addParameter(p, 'goalBias', 0.1, @isnumeric);
            addParameter(p, 'goalTolerance', 0.05, @isnumeric);
            addParameter(p, 'rewireRadius', 0.3, @isnumeric);
            addParameter(p, 'maxRewireNodes', 10, @isnumeric);
            addParameter(p, 'smoothPath', true, @islogical);
            
            parse(p, varargin{:});
            
            % 设置属性
            obj.AlgorithmName = 'RRT*';
            obj.AlgorithmType = 'global';
            obj.maxIterations = p.Results.maxIterations;
            obj.stepSize = p.Results.stepSize;
            obj.goalBias = p.Results.goalBias;
            obj.goalTolerance = p.Results.goalTolerance;
            obj.rewireRadius = p.Results.rewireRadius;
            obj.maxRewireNodes = p.Results.maxRewireNodes;
            obj.smoothPath = p.Results.smoothPath;
            
            % 初始化
            obj.tree = [];
            obj.goalNode = [];
            obj.bestPath = [];
            obj.bestCost = inf;
            obj.currentIteration = 0;
        end
        
        function [path, info] = planPath(obj, startPos, goalPos, environmentMap, robotState)
            %PLANPATH 规划路径
            % 输入:
            %   startPos - 起始位置 [x, y] 或 [x, y, theta]
            %   goalPos - 目标位置 [x, y] 或 [x, y, theta]
            %   environmentMap - 环境地图对象
            %   robotState - 机器人状态对象 (可选)
            % 输出:
            %   path - 路径点数组 (PathPoint对象)
            %   info - 规划信息结构体
            
            % 记录开始时间
            startTime = tic;
            
            % 初始化
            obj.resetPlanner();
            
            % 转换为2D位置
            start2D = startPos(1:2);
            goal2D = goalPos(1:2);
            
            % 检查起点和终点是否有效
            if ~environmentMap.isFree(start2D)
                path = [];
                info = obj.createFailureInfo('Start position is occupied', toc(startTime));
                return;
            end
            
            if ~environmentMap.isFree(goal2D)
                path = [];
                info = obj.createFailureInfo('Goal position is occupied', toc(startTime));
                return;
            end
            
            % 设置采样边界
            obj.setSamplingBounds(environmentMap, start2D, goal2D);
            
            % 创建根节点
            rootNode = obj.createNode(start2D, [], 0);
            obj.tree = rootNode;
            
            % RRT*主循环
            for iter = 1:obj.maxIterations
                obj.currentIteration = iter;
                
                % 采样随机点
                if rand < obj.goalBias
                    randomPoint = goal2D;
                else
                    randomPoint = obj.sampleRandomPoint();
                end
                
                % 找到最近节点
                nearestNode = obj.findNearestNode(randomPoint);
                
                % 扩展新节点
                newNode = obj.steer(nearestNode, randomPoint);
                
                % 检查路径是否无碰撞
                if ~obj.isPathFree(nearestNode.position, newNode.position, environmentMap)
                    continue;
                end
                
                % 找到附近节点
                nearNodes = obj.findNearNodes(newNode);
                
                % 选择最佳父节点
                bestParent = obj.chooseBestParent(newNode, nearNodes, environmentMap);
                newNode.parent = bestParent;
                newNode.cost = bestParent.cost + norm(newNode.position - bestParent.position);
                
                % 添加到树中
                obj.tree = [obj.tree, newNode];
                
                % 重连接附近节点
                obj.rewire(newNode, nearNodes, environmentMap);
                
                % 检查是否到达目标
                if norm(newNode.position - goal2D) <= obj.goalTolerance
                    goalNode = obj.createNode(goal2D, newNode, newNode.cost + norm(goal2D - newNode.position));
                    
                    % 检查到目标的路径是否自由
                    if obj.isPathFree(newNode.position, goal2D, environmentMap)
                        obj.tree = [obj.tree, goalNode];
                        
                        % 更新最佳路径
                        if goalNode.cost < obj.bestCost
                            obj.bestCost = goalNode.cost;
                            obj.goalNode = goalNode;
                            obj.bestPath = obj.extractPath(goalNode);
                        end
                    end
                end
                
                % 如果已找到路径且达到足够迭代次数，可以提前退出
                if ~isempty(obj.bestPath) && iter > obj.maxIterations * 0.5
                    % 继续优化一段时间后退出
                    if iter > obj.maxIterations * 0.8
                        break;
                    end
                end
            end
            
            % 检查是否找到路径
            if isempty(obj.bestPath)
                path = [];
                info = obj.createFailureInfo('No path found', toc(startTime));
                return;
            end
            
            % 转换为PathPoint对象
            path = obj.nodesToPathPoints(obj.bestPath, startPos, goalPos);
            
            % 路径后处理
            if obj.smoothPath && length(path) > 2
                path = obj.smoothPathPoints(path, environmentMap);
            end
            
            % 创建成功信息
            info = obj.createSuccessInfo(path, toc(startTime));
        end
        
        function isValid = validatePath(obj, path, environmentMap, robotState)
            %VALIDATEPATH 验证路径有效性
            % 输入:
            %   path - 路径点数组
            %   environmentMap - 环境地图
            %   robotState - 机器人状态 (可选)
            % 输出:
            %   isValid - 路径是否有效
            
            if isempty(path)
                isValid = false;
                return;
            end
            
            isValid = true;
            
            % 检查每个路径点
            for i = 1:length(path)
                point = path(i);
                
                % 检查位置是否自由
                if ~environmentMap.isFree(point.position(1:2))
                    isValid = false;
                    obj.logMessage(sprintf('Path point %d is occupied', i), 'warning');
                    return;
                end
            end
            
            % 检查路径连续性
            for i = 2:length(path)
                prevPoint = path(i-1);
                currPoint = path(i);
                
                % 检查线段是否与障碍物碰撞
                if ~obj.isPathFree(prevPoint.position(1:2), currPoint.position(1:2), environmentMap)
                    isValid = false;
                    obj.logMessage(sprintf('Path segment %d-%d collides with obstacles', i-1, i), 'warning');
                    return;
                end
            end
        end
        
        function cost = calculateCost(obj, path, environmentMap, robotState)
            %CALCULATECOST 计算路径代价
            % 输入:
            %   path - 路径点数组
            %   environmentMap - 环境地图
            %   robotState - 机器人状态 (可选)
            % 输出:
            %   cost - 路径总代价
            
            if isempty(path)
                cost = inf;
                return;
            end
            
            % 计算路径长度
            cost = PathPoint.calculatePathLength(path);
            
            % 添加平滑度代价
            if length(path) > 2
                smoothnessCost = 0;
                for i = 2:length(path)-1
                    prevPoint = path(i-1);
                    currPoint = path(i);
                    nextPoint = path(i+1);
                    
                    % 计算曲率
                    curvature = currPoint.calculateCurvature(prevPoint, nextPoint);
                    smoothnessCost = smoothnessCost + abs(curvature);
                end
                cost = cost + smoothnessCost * 0.1;
            end
            
            % 添加安全代价
            for i = 1:length(path)
                point = path(i);
                uncertainty = environmentMap.getUncertainty(point.position(1:2));
                cost = cost + uncertainty * 0.05;
            end
        end
        
        function resetPlanner(obj)
            %RESETPLANNER 重置规划器状态
            obj.tree = [];
            obj.goalNode = [];
            obj.bestPath = [];
            obj.bestCost = inf;
            obj.currentIteration = 0;
        end
        
        function setSamplingBounds(obj, environmentMap, startPos, goalPos)
            %SETSAMPLINGBOUNDS 设置采样边界
            % 输入:
            %   environmentMap - 环境地图
            %   startPos - 起始位置
            %   goalPos - 目标位置
            
            % 基于地图边界设置
            mapBounds = environmentMap.getBounds();
            
            % 扩展边界以包含起点和终点
            minX = min([mapBounds(1), startPos(1), goalPos(1)]) - 0.5;
            maxX = max([mapBounds(2), startPos(1), goalPos(1)]) + 0.5;
            minY = min([mapBounds(3), startPos(2), goalPos(2)]) - 0.5;
            maxY = max([mapBounds(4), startPos(2), goalPos(2)]) + 0.5;
            
            obj.samplingBounds = [minX, maxX, minY, maxY];
        end
        
        function node = createNode(obj, position, parent, cost)
            %CREATENODE 创建节点
            % 输入:
            %   position - 位置 [x, y]
            %   parent - 父节点
            %   cost - 从根节点到此节点的代价
            % 输出:
            %   node - 节点结构体
            
            node = struct();
            node.position = position;
            node.parent = parent;
            node.cost = cost;
            node.children = [];
        end
        
        function randomPoint = sampleRandomPoint(obj)
            %SAMPLERANDOMPOINT 采样随机点
            % 输出:
            %   randomPoint - 随机采样点 [x, y]
            
            x = obj.samplingBounds(1) + rand * (obj.samplingBounds(2) - obj.samplingBounds(1));
            y = obj.samplingBounds(3) + rand * (obj.samplingBounds(4) - obj.samplingBounds(3));
            randomPoint = [x, y];
        end
        
        function nearestNode = findNearestNode(obj, point)
            %FINDNEARESTNODE 找到最近节点
            % 输入:
            %   point - 目标点
            % 输出:
            %   nearestNode - 最近的节点
            
            minDist = inf;
            nearestNode = obj.tree(1);
            
            for i = 1:length(obj.tree)
                node = obj.tree(i);
                dist = norm(node.position - point);
                
                if dist < minDist
                    minDist = dist;
                    nearestNode = node;
                end
            end
        end
        
        function newNode = steer(obj, fromNode, toPoint)
            %STEER 从节点向目标点扩展
            % 输入:
            %   fromNode - 起始节点
            %   toPoint - 目标点
            % 输出:
            %   newNode - 新节点
            
            direction = toPoint - fromNode.position;
            distance = norm(direction);
            
            if distance <= obj.stepSize
                newPosition = toPoint;
            else
                direction = direction / distance;
                newPosition = fromNode.position + direction * obj.stepSize;
            end
            
            newNode = obj.createNode(newPosition, fromNode, fromNode.cost + norm(newPosition - fromNode.position));
        end
        
        function nearNodes = findNearNodes(obj, node)
            %FINDNEARNODES 找到附近节点
            % 输入:
            %   node - 中心节点
            % 输出:
            %   nearNodes - 附近节点数组
            
            % 计算动态半径
            n = length(obj.tree);
            radius = min(obj.rewireRadius, obj.GAMMA_RRT_STAR * (log(n)/n)^(1/2));
            
            nearNodes = [];
            for i = 1:length(obj.tree)
                treeNode = obj.tree(i);
                if norm(treeNode.position - node.position) <= radius
                    nearNodes = [nearNodes, treeNode];
                end
            end
            
            % 限制节点数量
            if length(nearNodes) > obj.maxRewireNodes
                % 按距离排序并取前N个
                distances = zeros(1, length(nearNodes));
                for i = 1:length(nearNodes)
                    distances(i) = norm(nearNodes(i).position - node.position);
                end
                [~, indices] = sort(distances);
                nearNodes = nearNodes(indices(1:obj.maxRewireNodes));
            end
        end
        
        function bestParent = chooseBestParent(obj, node, nearNodes, environmentMap)
            %CHOOSEBESTPARENT 选择最佳父节点
            % 输入:
            %   node - 目标节点
            %   nearNodes - 候选父节点
            %   environmentMap - 环境地图
            % 输出:
            %   bestParent - 最佳父节点
            
            bestCost = inf;
            bestParent = [];
            
            for i = 1:length(nearNodes)
                candidateParent = nearNodes(i);
                
                % 检查路径是否自由
                if obj.isPathFree(candidateParent.position, node.position, environmentMap)
                    cost = candidateParent.cost + norm(node.position - candidateParent.position);
                    
                    if cost < bestCost
                        bestCost = cost;
                        bestParent = candidateParent;
                    end
                end
            end
            
            % 如果没有找到有效父节点，使用原始父节点
            if isempty(bestParent)
                bestParent = node.parent;
            end
        end
        
        function rewire(obj, newNode, nearNodes, environmentMap)
            %REWIRE 重连接附近节点
            % 输入:
            %   newNode - 新添加的节点
            %   nearNodes - 附近节点
            %   environmentMap - 环境地图
            
            for i = 1:length(nearNodes)
                nearNode = nearNodes(i);
                
                % 跳过新节点本身
                if isequal(nearNode.position, newNode.position)
                    continue;
                end
                
                % 计算通过新节点的代价
                newCost = newNode.cost + norm(nearNode.position - newNode.position);
                
                % 如果代价更低且路径自由，则重连接
                if newCost < nearNode.cost && obj.isPathFree(newNode.position, nearNode.position, environmentMap)
                    % 更新父节点
                    oldParent = nearNode.parent;
                    nearNode.parent = newNode;
                    nearNode.cost = newCost;
                    
                    % 更新树结构中的对应节点
                    for j = 1:length(obj.tree)
                        if isequal(obj.tree(j).position, nearNode.position)
                            obj.tree(j) = nearNode;
                            break;
                        end
                    end
                    
                    % 递归更新子节点代价
                    obj.updateChildrenCost(nearNode);
                end
            end
        end
        
        function updateChildrenCost(obj, node)
            %UPDATECHILDRENCOST 递归更新子节点代价
            % 输入:
            %   node - 父节点
            
            for i = 1:length(obj.tree)
                treeNode = obj.tree(i);
                
                if ~isempty(treeNode.parent) && isequal(treeNode.parent.position, node.position)
                    % 更新子节点代价
                    treeNode.cost = node.cost + norm(treeNode.position - node.position);
                    obj.tree(i) = treeNode;
                    
                    % 递归更新
                    obj.updateChildrenCost(treeNode);
                end
            end
        end
        
        function isFree = isPathFree(obj, start, goal, environmentMap)
            %ISPATHFREE 检查路径是否自由
            % 输入:
            %   start - 起始点
            %   goal - 终点
            %   environmentMap - 环境地图
            % 输出:
            %   isFree - 是否自由
            
            distance = norm(goal - start);
            numSteps = ceil(distance / environmentMap.resolution);
            
            if numSteps <= 1
                isFree = environmentMap.isFree(goal);
                return;
            end
            
            for i = 0:numSteps
                t = i / numSteps;
                point = (1-t) * start + t * goal;
                
                if ~environmentMap.isFree(point)
                    isFree = false;
                    return;
                end
            end
            
            isFree = true;
        end
        
        function pathNodes = extractPath(obj, goalNode)
            %EXTRACTPATH 提取路径
            % 输入:
            %   goalNode - 目标节点
            % 输出:
            %   pathNodes - 路径节点数组
            
            pathNodes = [];
            currentNode = goalNode;
            
            while ~isempty(currentNode)
                pathNodes = [currentNode, pathNodes];
                currentNode = currentNode.parent;
            end
        end
        
        function pathPoints = nodesToPathPoints(obj, nodes, startPos, goalPos)
            %NODESTOPATHPOINTS 节点转换为路径点
            % 输入:
            %   nodes - 节点数组
            %   startPos - 起始位置
            %   goalPos - 目标位置
            % 输出:
            %   pathPoints - PathPoint对象数组
            
            n = length(nodes);
            pathPoints(n) = PathPoint([0, 0]);
            
            for i = 1:n
                node = nodes(i);
                
                % 设置位置
                if i == 1 && length(startPos) == 3
                    position = startPos; % 保持起始朝向
                elseif i == n && length(goalPos) == 3
                    position = goalPos; % 保持目标朝向
                else
                    position = [node.position, 0]; % 默认朝向
                end
                
                % 创建路径点
                pathPoints(i) = PathPoint(position, ...
                    'cost', node.cost, ...
                    'nodeType', obj.getNodeType(i, n));
            end
        end
        
        function nodeType = getNodeType(obj, index, totalNodes)
            %GETNODETYPE 获取节点类型
            % 输入:
            %   index - 节点索引
            %   totalNodes - 总节点数
            % 输出:
            %   nodeType - 节点类型
            
            if index == 1
                nodeType = 'start';
            elseif index == totalNodes
                nodeType = 'goal';
            else
                nodeType = 'waypoint';
            end
        end
        
        function smoothedPath = smoothPathPoints(obj, path, environmentMap)
            %SMOOTHPATHPOINTS 平滑路径点
            % 输入:
            %   path - 原始路径
            %   environmentMap - 环境地图
            % 输出:
            %   smoothedPath - 平滑后的路径
            
            if length(path) <= 2
                smoothedPath = path;
                return;
            end
            
            % 应用路径简化
            smoothedPath = obj.simplifyPath(path, environmentMap);
            
            % 应用平滑滤波
            if length(smoothedPath) > 2
                smoothedPath = PathPoint.smoothPath(smoothedPath, 0.3);
            end
        end
        
        function simplifiedPath = simplifyPath(obj, path, environmentMap)
            %SIMPLIFYPATH 简化路径
            % 输入:
            %   path - 原始路径
            %   environmentMap - 环境地图
            % 输出:
            %   simplifiedPath - 简化后的路径
            
            if length(path) <= 2
                simplifiedPath = path;
                return;
            end
            
            simplifiedPath = [path(1)];
            i = 1;
            
            while i < length(path)
                j = length(path);
                
                % 找到最远的可直达点
                while j > i + 1
                    if obj.isPathFree(path(i).position(1:2), path(j).position(1:2), environmentMap)
                        break;
                    end
                    j = j - 1;
                end
                
                if j > i + 1
                    simplifiedPath = [simplifiedPath, path(j)];
                    i = j;
                else
                    simplifiedPath = [simplifiedPath, path(i+1)];
                    i = i + 1;
                end
            end
        end
        
        function info = createSuccessInfo(obj, path, planningTime)
            %CREATESUCCESSINFO 创建成功信息
            % 输入:
            %   path - 规划的路径
            %   planningTime - 规划时间
            % 输出:
            %   info - 信息结构体
            
            info = struct();
            info.success = true;
            info.planningTime = planningTime;
            info.pathLength = PathPoint.calculatePathLength(path);
            info.numWaypoints = length(path);
            info.iterations = obj.currentIteration;
            info.nodesExpanded = length(obj.tree);
            info.algorithm = obj.AlgorithmName;
            info.bestCost = obj.bestCost;
            info.message = 'Path planning successful';
        end
        
        function info = createFailureInfo(obj, message, planningTime)
            %CREATEFAILUREINFO 创建失败信息
            % 输入:
            %   message - 失败消息
            %   planningTime - 规划时间
            % 输出:
            %   info - 信息结构体
            
            info = struct();
            info.success = false;
            info.planningTime = planningTime;
            info.pathLength = 0;
            info.numWaypoints = 0;
            info.iterations = obj.currentIteration;
            info.nodesExpanded = length(obj.tree);
            info.algorithm = obj.AlgorithmName;
            info.bestCost = inf;
            info.message = message;
        end
    end
end