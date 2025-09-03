classdef AStarPlanner < PathPlannerInterface
    %ASTARPLANNER A*路径规划算法实现
    %   基于A*算法的全局路径规划器，适用于ABU2026比赛
    %   支持5cm精度要求和秒级实时性
    
    properties
        heuristicWeight     % 启发式权重
        maxIterations       % 最大迭代次数
        goalTolerance       % 目标容差 (米)
        allowDiagonal       % 是否允许对角线移动
        tieBreaker          % 打破平局的方法
        smoothPath          % 是否平滑路径
        openSet             % 开放集合
        closedSet           % 关闭集合
        cameFrom            % 父节点映射
        gScore              % g值 (从起点到当前点的实际代价)
        fScore              % f值 (g值 + h值)
        currentIteration    % 当前迭代次数
    end
    
    properties (Constant)
        SQRT2 = sqrt(2);    % 对角线移动代价
        DIRECTIONS_4 = [0, 1; 1, 0; 0, -1; -1, 0];  % 4方向
        DIRECTIONS_8 = [0, 1; 1, 0; 0, -1; -1, 0; 1, 1; 1, -1; -1, 1; -1, -1];  % 8方向
    end
    
    methods
        function obj = AStarPlanner(varargin)
            %ASTARPLANNER 构造函数
            % 输入:
            %   varargin - 可选参数对
            %     'heuristicWeight' - 启发式权重 (默认1.0)
            %     'maxIterations' - 最大迭代次数 (默认10000)
            %     'goalTolerance' - 目标容差 (默认0.05m)
            %     'allowDiagonal' - 是否允许对角线 (默认true)
            %     'tieBreaker' - 打破平局方法 (默认'none')
            %     'smoothPath' - 是否平滑路径 (默认true)
            
            % 调用父类构造函数
            obj@PathPlannerInterface();
            
            % 解析输入参数
            p = inputParser;
            addParameter(p, 'heuristicWeight', 1.0, @isnumeric);
            addParameter(p, 'maxIterations', 10000, @isnumeric);
            addParameter(p, 'goalTolerance', 0.05, @isnumeric);
            addParameter(p, 'allowDiagonal', true, @islogical);
            addParameter(p, 'tieBreaker', 'none', @ischar);
            addParameter(p, 'smoothPath', true, @islogical);
            
            parse(p, varargin{:});
            
            % 设置属性
            obj.AlgorithmName = 'A*';
            obj.AlgorithmType = 'global';
            obj.heuristicWeight = p.Results.heuristicWeight;
            obj.maxIterations = p.Results.maxIterations;
            obj.goalTolerance = p.Results.goalTolerance;
            obj.allowDiagonal = p.Results.allowDiagonal;
            obj.tieBreaker = p.Results.tieBreaker;
            obj.smoothPath = p.Results.smoothPath;
            
            % 初始化数据结构
            obj.openSet = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.closedSet = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.cameFrom = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.gScore = containers.Map('KeyType', 'char', 'ValueType', 'double');
            obj.fScore = containers.Map('KeyType', 'char', 'ValueType', 'double');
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
            
            % 创建起始和目标节点
            startNode = obj.createNode(start2D, 0, obj.heuristic(start2D, goal2D));
            goalNode = obj.createNode(goal2D, inf, 0);
            
            % 初始化开放集合
            startKey = obj.nodeToKey(startNode);
            obj.openSet(startKey) = startNode;
            obj.gScore(startKey) = 0;
            obj.fScore(startKey) = obj.heuristic(start2D, goal2D);
            
            % A*主循环
            while ~isempty(obj.openSet) && obj.currentIteration < obj.maxIterations
                obj.currentIteration = obj.currentIteration + 1;
                
                % 选择f值最小的节点
                currentNode = obj.selectBestNode();
                currentKey = obj.nodeToKey(currentNode);
                
                % 检查是否到达目标
                if obj.isGoalReached(currentNode.position, goal2D)
                    % 重构路径
                    pathNodes = obj.reconstructPath(currentNode, startNode);
                    
                    % 转换为PathPoint对象
                    path = obj.nodesToPathPoints(pathNodes, startPos, goalPos);
                    
                    % 路径后处理
                    if obj.smoothPath && length(path) > 2
                        path = obj.smoothPathPoints(path, environmentMap);
                    end
                    
                    % 创建成功信息
                    info = obj.createSuccessInfo(path, toc(startTime));
                    return;
                end
                
                % 将当前节点移到关闭集合
                obj.openSet.remove(currentKey);
                obj.closedSet(currentKey) = currentNode;
                
                % 扩展邻居节点
                neighbors = obj.getNeighbors(currentNode, environmentMap);
                
                for i = 1:length(neighbors)
                    neighbor = neighbors(i);
                    neighborKey = obj.nodeToKey(neighbor);
                    
                    % 跳过已在关闭集合中的节点
                    if obj.closedSet.isKey(neighborKey)
                        continue;
                    end
                    
                    % 计算从起点到邻居的代价
                    tentativeG = obj.gScore(currentKey) + obj.moveCost(currentNode, neighbor);
                    
                    % 如果邻居不在开放集合中，添加它
                    if ~obj.openSet.isKey(neighborKey)
                        obj.openSet(neighborKey) = neighbor;
                        obj.gScore(neighborKey) = inf;
                    end
                    
                    % 如果找到更好的路径，更新邻居
                    if tentativeG < obj.gScore(neighborKey)
                        obj.cameFrom(neighborKey) = currentNode;
                        obj.gScore(neighborKey) = tentativeG;
                        
                        hCost = obj.heuristic(neighbor.position, goal2D);
                        obj.fScore(neighborKey) = tentativeG + obj.heuristicWeight * hCost;
                        
                        % 应用打破平局策略
                        if ~strcmp(obj.tieBreaker, 'none')
                            obj.fScore(neighborKey) = obj.applyTieBreaker(obj.fScore(neighborKey), neighbor, startNode, goalNode);
                        end
                    end
                end
            end
            
            % 未找到路径
            path = [];
            if obj.currentIteration >= obj.maxIterations
                info = obj.createFailureInfo('Maximum iterations reached', toc(startTime));
            else
                info = obj.createFailureInfo('No path found', toc(startTime));
            end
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
                
                % 检查路径点是否有效
                if ~point.isValid
                    isValid = false;
                    obj.logMessage(sprintf('Path point %d is invalid', i), 'warning');
                    return;
                end
            end
            
            % 检查路径连续性
            for i = 2:length(path)
                prevPoint = path(i-1);
                currPoint = path(i);
                
                % 检查距离是否合理
                distance = currPoint.distanceTo(prevPoint);
                if distance > 0.5 % 50cm最大步长
                    isValid = false;
                    obj.logMessage(sprintf('Path segment %d-%d is too long: %.2fm', i-1, i, distance), 'warning');
                    return;
                end
                
                % 检查线段是否与障碍物碰撞
                if ~obj.isLineSegmentFree(prevPoint.position(1:2), currPoint.position(1:2), environmentMap)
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
            
            cost = 0;
            
            % 计算路径长度代价
            pathLength = PathPoint.calculatePathLength(path);
            cost = cost + pathLength;
            
            % 计算转弯代价
            if length(path) > 2
                for i = 2:length(path)-1
                    prevPoint = path(i-1);
                    currPoint = path(i);
                    nextPoint = path(i+1);
                    
                    % 计算转弯角度
                    angle1 = currPoint.angleTo(prevPoint);
                    angle2 = nextPoint.angleTo(currPoint);
                    turnAngle = abs(angle2 - angle1);
                    
                    % 归一化角度
                    while turnAngle > pi
                        turnAngle = turnAngle - 2*pi;
                    end
                    turnAngle = abs(turnAngle);
                    
                    % 添加转弯代价
                    cost = cost + turnAngle * 0.1; % 转弯代价权重
                end
            end
            
            % 计算接近障碍物的代价
            for i = 1:length(path)
                point = path(i);
                occupancy = environmentMap.getOccupancy(point.position(1:2));
                uncertainty = environmentMap.getUncertainty(point.position(1:2));
                
                % 添加风险代价
                cost = cost + occupancy * 0.5 + uncertainty * 0.2;
            end
        end
        
        function resetPlanner(obj)
            %RESETPLANNER 重置规划器状态
            obj.openSet = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.closedSet = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.cameFrom = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.gScore = containers.Map('KeyType', 'char', 'ValueType', 'double');
            obj.fScore = containers.Map('KeyType', 'char', 'ValueType', 'double');
            obj.currentIteration = 0;
        end
        
        function node = createNode(obj, position, gCost, hCost)
            %CREATENODE 创建节点
            % 输入:
            %   position - 位置 [x, y]
            %   gCost - g代价
            %   hCost - h代价
            % 输出:
            %   node - 节点结构体
            
            node = struct();
            node.position = position;
            node.gCost = gCost;
            node.hCost = hCost;
            node.fCost = gCost + hCost;
        end
        
        function key = nodeToKey(obj, node)
            %NODETOKEY 节点转换为键值
            % 输入:
            %   node - 节点结构体
            % 输出:
            %   key - 字符串键值
            
            % 量化位置到网格
            gridX = round(node.position(1) / 0.05); % 5cm网格
            gridY = round(node.position(2) / 0.05);
            key = sprintf('%d_%d', gridX, gridY);
        end
        
        function bestNode = selectBestNode(obj)
            %SELECTBESTNODE 选择最佳节点
            % 输出:
            %   bestNode - f值最小的节点
            
            keys = obj.openSet.keys;
            bestKey = keys{1};
            bestF = obj.fScore(bestKey);
            
            for i = 2:length(keys)
                key = keys{i};
                f = obj.fScore(key);
                
                if f < bestF
                    bestF = f;
                    bestKey = key;
                end
            end
            
            bestNode = obj.openSet(bestKey);
        end
        
        function reached = isGoalReached(obj, currentPos, goalPos)
            %ISGOALREACHED 检查是否到达目标
            % 输入:
            %   currentPos - 当前位置
            %   goalPos - 目标位置
            % 输出:
            %   reached - 是否到达
            
            distance = norm(currentPos - goalPos);
            reached = distance <= obj.goalTolerance;
        end
        
        function neighbors = getNeighbors(obj, node, environmentMap)
            %GETNEIGHBORS 获取邻居节点
            % 输入:
            %   node - 当前节点
            %   environmentMap - 环境地图
            % 输出:
            %   neighbors - 邻居节点数组
            
            if obj.allowDiagonal
                directions = obj.DIRECTIONS_8;
            else
                directions = obj.DIRECTIONS_4;
            end
            
            neighbors = [];
            stepSize = environmentMap.resolution;
            
            for i = 1:size(directions, 1)
                dir = directions(i, :);
                newPos = node.position + dir * stepSize;
                
                % 检查位置是否有效且自由
                if environmentMap.isValidPosition(newPos) && environmentMap.isFree(newPos)
                    neighbor = obj.createNode(newPos, inf, 0);
                    neighbors = [neighbors, neighbor];
                end
            end
        end
        
        function cost = moveCost(obj, fromNode, toNode)
            %MOVECOST 计算移动代价
            % 输入:
            %   fromNode - 起始节点
            %   toNode - 目标节点
            % 输出:
            %   cost - 移动代价
            
            distance = norm(toNode.position - fromNode.position);
            
            % 对角线移动代价更高
            if abs(distance - obj.SQRT2 * 0.05) < 1e-6 % 对角线移动
                cost = obj.SQRT2;
            else
                cost = 1.0;
            end
        end
        
        function h = heuristic(obj, pos1, pos2)
            %HEURISTIC 启发式函数
            % 输入:
            %   pos1, pos2 - 两个位置
            % 输出:
            %   h - 启发式值
            
            % 使用欧几里得距离
            h = norm(pos1 - pos2);
        end
        
        function fCost = applyTieBreaker(obj, fCost, node, startNode, goalNode)
            %APPLYTIEBREAKER 应用打破平局策略
            % 输入:
            %   fCost - 原始f代价
            %   node - 当前节点
            %   startNode - 起始节点
            %   goalNode - 目标节点
            % 输出:
            %   fCost - 调整后的f代价
            
            switch obj.tieBreaker
                case 'cross_product'
                    % 使用叉积打破平局
                    dx1 = node.position(1) - goalNode.position(1);
                    dy1 = node.position(2) - goalNode.position(2);
                    dx2 = startNode.position(1) - goalNode.position(1);
                    dy2 = startNode.position(2) - goalNode.position(2);
                    cross = abs(dx1*dy2 - dx2*dy1);
                    fCost = fCost + cross * 0.001;
                    
                case 'prefer_straight'
                    % 偏好直线路径
                    if abs(node.position(1) - startNode.position(1)) < 1e-6 || ...
                       abs(node.position(2) - startNode.position(2)) < 1e-6
                        fCost = fCost - 0.001;
                    end
            end
        end
        
        function pathNodes = reconstructPath(obj, goalNode, startNode)
            %RECONSTRUCTPATH 重构路径
            % 输入:
            %   goalNode - 目标节点
            %   startNode - 起始节点
            % 输出:
            %   pathNodes - 路径节点数组
            
            pathNodes = [];
            currentNode = goalNode;
            
            while true
                pathNodes = [currentNode, pathNodes];
                
                currentKey = obj.nodeToKey(currentNode);
                if ~obj.cameFrom.isKey(currentKey)
                    break;
                end
                
                currentNode = obj.cameFrom(currentKey);
                
                % 防止无限循环
                if length(pathNodes) > obj.maxIterations
                    break;
                end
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
                    'cost', node.gCost, ...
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
            
            smoothedPath = path;
            
            % 应用路径简化
            smoothedPath = obj.simplifyPath(smoothedPath, environmentMap);
            
            % 应用平滑滤波
            smoothedPath = PathPoint.smoothPath(smoothedPath, 0.3);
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
                    if obj.isLineSegmentFree(path(i).position(1:2), path(j).position(1:2), environmentMap)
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
        
        function isFree = isLineSegmentFree(obj, start, goal, environmentMap)
            %ISLINESEGMENTFREE 检查线段是否自由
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
            info.nodesExpanded = obj.closedSet.Count;
            info.algorithm = obj.AlgorithmName;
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
            info.nodesExpanded = obj.closedSet.Count;
            info.algorithm = obj.AlgorithmName;
            info.message = message;
        end
    end
end