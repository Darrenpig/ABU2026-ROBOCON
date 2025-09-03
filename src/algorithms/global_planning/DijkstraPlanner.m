classdef DijkstraPlanner < PathPlannerInterface
    %DIJKSTRAPLANNER Dijkstra路径规划算法实现
    %   基于Dijkstra算法的全局路径规划器，适用于ABU2026比赛
    %   保证找到最优路径，适用于静态环境
    
    properties
        maxIterations       % 最大迭代次数
        goalTolerance       % 目标容差 (米)
        allowDiagonal       % 是否允许对角线移动
        smoothPath          % 是否平滑路径
        openSet             % 开放集合 (优先队列)
        closedSet           % 关闭集合
        distances           % 距离映射
        previous            % 前驱节点映射
        currentIteration    % 当前迭代次数
    end
    
    properties (Constant)
        SQRT2 = sqrt(2);    % 对角线移动代价
        DIRECTIONS_4 = [0, 1; 1, 0; 0, -1; -1, 0];  % 4方向
        DIRECTIONS_8 = [0, 1; 1, 0; 0, -1; -1, 0; 1, 1; 1, -1; -1, 1; -1, -1];  % 8方向
    end
    
    methods
        function obj = DijkstraPlanner(varargin)
            %DIJKSTRAPLANNER 构造函数
            % 输入:
            %   varargin - 可选参数对
            %     'maxIterations' - 最大迭代次数 (默认50000)
            %     'goalTolerance' - 目标容差 (默认0.05m)
            %     'allowDiagonal' - 是否允许对角线 (默认true)
            %     'smoothPath' - 是否平滑路径 (默认true)
            
            % 调用父类构造函数
            obj@PathPlannerInterface();
            
            % 解析输入参数
            p = inputParser;
            addParameter(p, 'maxIterations', 50000, @isnumeric);
            addParameter(p, 'goalTolerance', 0.05, @isnumeric);
            addParameter(p, 'allowDiagonal', true, @islogical);
            addParameter(p, 'smoothPath', true, @islogical);
            
            parse(p, varargin{:});
            
            % 设置属性
            obj.AlgorithmName = 'Dijkstra';
            obj.AlgorithmType = 'global';
            obj.maxIterations = p.Results.maxIterations;
            obj.goalTolerance = p.Results.goalTolerance;
            obj.allowDiagonal = p.Results.allowDiagonal;
            obj.smoothPath = p.Results.smoothPath;
            
            % 初始化数据结构
            obj.openSet = [];
            obj.closedSet = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.distances = containers.Map('KeyType', 'char', 'ValueType', 'double');
            obj.previous = containers.Map('KeyType', 'char', 'ValueType', 'any');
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
            
            % 创建起始节点
            startNode = obj.createNode(start2D);
            goalNode = obj.createNode(goal2D);
            
            % 初始化起始节点
            startKey = obj.nodeToKey(startNode);
            obj.distances(startKey) = 0;
            obj.openSet = [obj.openSet; struct('node', startNode, 'distance', 0)];
            
            % Dijkstra主循环
            while ~isempty(obj.openSet) && obj.currentIteration < obj.maxIterations
                obj.currentIteration = obj.currentIteration + 1;
                
                % 选择距离最小的节点
                [currentNode, currentDistance] = obj.extractMin();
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
                    
                    % 计算到邻居的距离
                    edgeWeight = obj.calculateEdgeWeight(currentNode, neighbor, environmentMap);
                    tentativeDistance = currentDistance + edgeWeight;
                    
                    % 检查是否找到更短路径
                    if ~obj.distances.isKey(neighborKey) || tentativeDistance < obj.distances(neighborKey)
                        obj.distances(neighborKey) = tentativeDistance;
                        obj.previous(neighborKey) = currentNode;
                        
                        % 更新或添加到开放集合
                        obj.updateOpenSet(neighbor, tentativeDistance);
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
            
            % 计算地形代价
            for i = 1:length(path)
                point = path(i);
                
                % 获取地形信息
                occupancy = environmentMap.getOccupancy(point.position(1:2));
                uncertainty = environmentMap.getUncertainty(point.position(1:2));
                
                % 添加地形代价
                terrainCost = occupancy * 10 + uncertainty * 2;
                cost = cost + terrainCost;
            end
            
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
                    cost = cost + turnAngle * 0.1;
                end
            end
        end
        
        function resetPlanner(obj)
            %RESETPLANNER 重置规划器状态
            obj.openSet = [];
            obj.closedSet = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.distances = containers.Map('KeyType', 'char', 'ValueType', 'double');
            obj.previous = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.currentIteration = 0;
        end
        
        function node = createNode(obj, position)
            %CREATENODE 创建节点
            % 输入:
            %   position - 位置 [x, y]
            % 输出:
            %   node - 节点结构体
            
            node = struct();
            node.position = position;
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
        
        function [minNode, minDistance] = extractMin(obj)
            %EXTRACTMIN 提取最小距离节点
            % 输出:
            %   minNode - 最小距离节点
            %   minDistance - 最小距离
            
            if isempty(obj.openSet)
                minNode = [];
                minDistance = inf;
                return;
            end
            
            % 找到最小距离
            distances = [obj.openSet.distance];
            [minDistance, minIndex] = min(distances);
            
            % 提取节点
            minNode = obj.openSet(minIndex).node;
            
            % 从开放集合中移除
            obj.openSet(minIndex) = [];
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
                    neighbor = obj.createNode(newPos);
                    neighbors = [neighbors, neighbor];
                end
            end
        end
        
        function weight = calculateEdgeWeight(obj, fromNode, toNode, environmentMap)
            %CALCULATEEDGEWEIGHT 计算边权重
            % 输入:
            %   fromNode - 起始节点
            %   toNode - 目标节点
            %   environmentMap - 环境地图
            % 输出:
            %   weight - 边权重
            
            % 基础距离权重
            distance = norm(toNode.position - fromNode.position);
            
            % 对角线移动权重调整
            if abs(distance - obj.SQRT2 * environmentMap.resolution) < 1e-6
                weight = obj.SQRT2;
            else
                weight = 1.0;
            end
            
            % 添加地形权重
            midPoint = (fromNode.position + toNode.position) / 2;
            occupancy = environmentMap.getOccupancy(midPoint);
            uncertainty = environmentMap.getUncertainty(midPoint);
            
            % 地形代价
            terrainWeight = 1 + occupancy * 5 + uncertainty * 2;
            weight = weight * terrainWeight;
            
            % 添加接近障碍物的惩罚
            safetyMargin = 0.1; % 10cm安全边距
            if obj.isNearObstacle(toNode.position, environmentMap, safetyMargin)
                weight = weight * 1.5; % 增加50%权重
            end
        end
        
        function isNear = isNearObstacle(obj, position, environmentMap, margin)
            %ISNEAROBSTACLE 检查是否接近障碍物
            % 输入:
            %   position - 位置
            %   environmentMap - 环境地图
            %   margin - 安全边距
            % 输出:
            %   isNear - 是否接近障碍物
            
            % 检查周围区域
            checkPoints = [
                position + [margin, 0];
                position + [-margin, 0];
                position + [0, margin];
                position + [0, -margin];
                position + [margin, margin];
                position + [margin, -margin];
                position + [-margin, margin];
                position + [-margin, -margin]
            ];
            
            for i = 1:size(checkPoints, 1)
                point = checkPoints(i, :);
                if environmentMap.isValidPosition(point) && ~environmentMap.isFree(point)
                    isNear = true;
                    return;
                end
            end
            
            isNear = false;
        end
        
        function updateOpenSet(obj, node, distance)
            %UPDATEOPENSET 更新开放集合
            % 输入:
            %   node - 节点
            %   distance - 距离
            
            nodeKey = obj.nodeToKey(node);
            
            % 检查节点是否已在开放集合中
            found = false;
            for i = 1:length(obj.openSet)
                if strcmp(obj.nodeToKey(obj.openSet(i).node), nodeKey)
                    % 更新距离
                    obj.openSet(i).distance = distance;
                    found = true;
                    break;
                end
            end
            
            % 如果不在开放集合中，添加新节点
            if ~found
                obj.openSet = [obj.openSet; struct('node', node, 'distance', distance)];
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
                if ~obj.previous.isKey(currentKey)
                    break;
                end
                
                currentNode = obj.previous(currentKey);
                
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
                
                % 计算代价
                nodeKey = obj.nodeToKey(node);
                if obj.distances.isKey(nodeKey)
                    cost = obj.distances(nodeKey);
                else
                    cost = 0;
                end
                
                % 创建路径点
                pathPoints(i) = PathPoint(position, ...
                    'cost', cost, ...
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