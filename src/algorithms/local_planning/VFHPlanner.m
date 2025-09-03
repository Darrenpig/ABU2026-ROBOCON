classdef VFHPlanner < PathPlannerInterface
    %VFHPLANNER Vector Field Histogram局部路径规划算法实现
    %   基于VFH算法的局部路径规划器，适用于ABU2026比赛
    %   支持实时避障和方向选择
    
    properties
        % 机器人参数
        maxLinearVel        % 最大线速度 (m/s)
        maxAngularVel       % 最大角速度 (rad/s)
        robotRadius         % 机器人半径 (m)
        
        % VFH参数
        windowSize          % 活动窗口大小 (栅格数)
        sectorAngle         % 扇区角度 (rad)
        numSectors          % 扇区数量
        threshold           % 障碍物密度阈值
        
        % 平滑参数
        smoothingConstant   % 平滑常数
        historyWeight       % 历史权重
        
        % 目标参数
        targetWeight        % 目标方向权重
        currentWeight       % 当前方向权重
        previousWeight      % 前一方向权重
        
        % 安全参数
        safetyMargin        % 安全边距 (m)
        minTurnRadius       % 最小转弯半径 (m)
        
        % 内部状态
        histogram           % 极坐标直方图
        previousDirection   % 前一次选择的方向
        smoothedHistogram   % 平滑后的直方图
        candidateDirections % 候选方向
        
        % 性能参数
        lookAheadDistance   % 前瞻距离 (m)
        planningHorizon     % 规划时域 (s)
    end
    
    methods
        function obj = VFHPlanner(varargin)
            %VFHPLANNER 构造函数
            % 输入:
            %   varargin - 可选参数对
            
            % 调用父类构造函数
            obj@PathPlannerInterface();
            
            % 解析输入参数
            p = inputParser;
            addParameter(p, 'maxLinearVel', 1.0, @isnumeric);
            addParameter(p, 'maxAngularVel', pi/2, @isnumeric);
            addParameter(p, 'robotRadius', 0.15, @isnumeric);
            addParameter(p, 'windowSize', 33, @isnumeric);
            addParameter(p, 'sectorAngle', pi/36, @isnumeric); % 5度
            addParameter(p, 'threshold', 2.0, @isnumeric);
            addParameter(p, 'smoothingConstant', 5, @isnumeric);
            addParameter(p, 'historyWeight', 0.7, @isnumeric);
            addParameter(p, 'targetWeight', 5.0, @isnumeric);
            addParameter(p, 'currentWeight', 2.0, @isnumeric);
            addParameter(p, 'previousWeight', 1.0, @isnumeric);
            addParameter(p, 'safetyMargin', 0.05, @isnumeric);
            addParameter(p, 'minTurnRadius', 0.3, @isnumeric);
            addParameter(p, 'lookAheadDistance', 2.0, @isnumeric);
            addParameter(p, 'planningHorizon', 1.0, @isnumeric);
            
            parse(p, varargin{:});
            
            % 设置属性
            obj.AlgorithmName = 'VFH';
            obj.AlgorithmType = 'local';
            
            % 机器人参数
            obj.maxLinearVel = p.Results.maxLinearVel;
            obj.maxAngularVel = p.Results.maxAngularVel;
            obj.robotRadius = p.Results.robotRadius;
            
            % VFH参数
            obj.windowSize = p.Results.windowSize;
            obj.sectorAngle = p.Results.sectorAngle;
            obj.numSectors = ceil(2*pi / obj.sectorAngle);
            obj.threshold = p.Results.threshold;
            
            % 平滑参数
            obj.smoothingConstant = p.Results.smoothingConstant;
            obj.historyWeight = p.Results.historyWeight;
            
            % 目标参数
            obj.targetWeight = p.Results.targetWeight;
            obj.currentWeight = p.Results.currentWeight;
            obj.previousWeight = p.Results.previousWeight;
            
            % 安全参数
            obj.safetyMargin = p.Results.safetyMargin;
            obj.minTurnRadius = p.Results.minTurnRadius;
            
            % 性能参数
            obj.lookAheadDistance = p.Results.lookAheadDistance;
            obj.planningHorizon = p.Results.planningHorizon;
            
            % 初始化内部状态
            obj.histogram = zeros(obj.numSectors, 1);
            obj.previousDirection = 0;
            obj.smoothedHistogram = zeros(obj.numSectors, 1);
            obj.candidateDirections = [];
        end
        
        function [path, info] = planPath(obj, startPos, goalPos, environmentMap, robotState)
            %PLANPATH 规划VFH路径
            % 输入:
            %   startPos - 起始位置 [x, y, theta]
            %   goalPos - 目标位置 [x, y, theta] 或全局路径
            %   environmentMap - 环境地图对象
            %   robotState - 机器人状态对象
            % 输出:
            %   path - 路径点数组 (PathPoint对象)
            %   info - 规划信息结构体
            
            % 记录开始时间
            startTime = tic;
            
            % 处理输入
            if isa(goalPos, 'PathPoint')
                % 如果输入是全局路径
                localGoal = obj.extractLocalGoal(startPos, goalPos);
            elseif size(goalPos, 1) > 1
                % 如果输入是路径点数组
                localGoal = obj.extractLocalGoal(startPos, goalPos);
            else
                % 如果输入是单个目标点
                localGoal = goalPos;
            end
            
            % 1. 构建极坐标直方图
            obj.buildPolarHistogram(startPos, environmentMap);
            
            % 2. 平滑直方图
            obj.smoothHistogram();
            
            % 3. 寻找候选方向
            obj.findCandidateDirections();
            
            % 4. 选择最佳方向
            bestDirection = obj.selectBestDirection(startPos, localGoal);
            
            % 5. 生成路径
            if ~isempty(bestDirection)
                path = obj.generatePath(startPos, bestDirection, robotState);
                info = obj.createSuccessInfo(path, toc(startTime), bestDirection);
            else
                % 生成停止路径
                path = obj.generateStopPath(startPos);
                info = obj.createFailureInfo('No safe direction found', toc(startTime));
            end
            
            % 更新前一方向
            if ~isempty(bestDirection)
                obj.previousDirection = bestDirection;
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
            
            % 检查碰撞
            for i = 1:length(path)
                point = path(i);
                
                if obj.isCollision(point.position, environmentMap)
                    isValid = false;
                    obj.logMessage(sprintf('Path point %d causes collision', i), 'warning');
                    return;
                end
            end
            
            % 检查速度约束
            for i = 1:length(path)
                point = path(i);
                velocity = point.velocity;
                
                if abs(velocity(1)) > obj.maxLinearVel || abs(velocity(2)) > obj.maxAngularVel
                    isValid = false;
                    obj.logMessage(sprintf('Path point %d exceeds velocity limits', i), 'warning');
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
            
            % 路径长度代价
            pathLength = PathPoint.calculatePathLength(path);
            cost = cost + pathLength;
            
            % 障碍物接近代价
            for i = 1:length(path)
                point = path(i);
                obstacleDistance = obj.getMinObstacleDistance(point.position(1:2), environmentMap);
                
                if obstacleDistance < obj.robotRadius + obj.safetyMargin
                    cost = cost + 100; % 高惩罚
                else
                    % 距离越近代价越高
                    cost = cost + 1.0 / max(obstacleDistance, 0.1);
                end
            end
            
            % 方向变化代价
            for i = 2:length(path)
                prevPoint = path(i-1);
                currPoint = path(i);
                
                angleChange = abs(obj.normalizeAngle(currPoint.position(3) - prevPoint.position(3)));
                cost = cost + angleChange * 0.5;
            end
        end
        
        function resetPlanner(obj)
            %RESETPLANNER 重置规划器状态
            obj.histogram = zeros(obj.numSectors, 1);
            obj.previousDirection = 0;
            obj.smoothedHistogram = zeros(obj.numSectors, 1);
            obj.candidateDirections = [];
        end
        
        function localGoal = extractLocalGoal(obj, startPos, globalPath)
            %EXTRACTLOCALGOAL 从全局路径提取局部目标
            % 输入:
            %   startPos - 当前位置
            %   globalPath - 全局路径
            % 输出:
            %   localGoal - 局部目标位置
            
            if isempty(globalPath)
                localGoal = startPos;
                return;
            end
            
            % 找到最近的路径点
            distances = zeros(length(globalPath), 1);
            for i = 1:length(globalPath)
                pathPoint = globalPath(i);
                distances(i) = norm(pathPoint.position(1:2) - startPos(1:2));
            end
            
            [~, closestIndex] = min(distances);
            
            % 选择前瞻距离内的目标点
            for i = closestIndex:length(globalPath)
                pathPoint = globalPath(i);
                distance = norm(pathPoint.position(1:2) - startPos(1:2));
                
                if distance >= obj.lookAheadDistance
                    localGoal = pathPoint.position;
                    return;
                end
            end
            
            % 如果没有找到合适的前瞻点，使用最后一个点
            localGoal = globalPath(end).position;
        end
        
        function buildPolarHistogram(obj, robotPos, environmentMap)
            %BUILDPOLARHISTOGRAM 构建极坐标直方图
            % 输入:
            %   robotPos - 机器人位置 [x, y, theta]
            %   environmentMap - 环境地图
            
            % 初始化直方图
            obj.histogram = zeros(obj.numSectors, 1);
            
            % 获取活动窗口范围
            resolution = environmentMap.resolution;
            windowRadius = obj.windowSize * resolution / 2;
            
            % 机器人位置
            robotCenter = robotPos(1:2);
            
            % 遍历活动窗口内的栅格
            for dx = -windowRadius:resolution:windowRadius
                for dy = -windowRadius:resolution:windowRadius
                    checkPos = robotCenter + [dx, dy];
                    
                    % 检查是否在地图范围内
                    if ~environmentMap.isValidPosition(checkPos)
                        continue;
                    end
                    
                    % 计算距离和角度
                    distance = norm([dx, dy]);
                    if distance < resolution || distance > windowRadius
                        continue;
                    end
                    
                    angle = atan2(dy, dx);
                    
                    % 确定扇区索引
                    sectorIndex = obj.angleToSectorIndex(angle);
                    
                    % 如果是障碍物，增加直方图值
                    if ~environmentMap.isFree(checkPos)
                        % 障碍物密度与距离成反比
                        magnitude = obj.calculateObstacleMagnitude(distance, checkPos, environmentMap);
                        obj.histogram(sectorIndex) = obj.histogram(sectorIndex) + magnitude;
                    end
                end
            end
        end
        
        function magnitude = calculateObstacleMagnitude(obj, distance, position, environmentMap)
            %CALCULATEOBSTACLEMAGNITUDE 计算障碍物幅值
            % 输入:
            %   distance - 距离机器人的距离
            %   position - 障碍物位置
            %   environmentMap - 环境地图
            % 输出:
            %   magnitude - 障碍物幅值
            
            % 基础幅值（与距离成反比）
            baseMagnitude = 1.0 / max(distance, 0.1);
            
            % 考虑机器人尺寸的放大系数
            enlargementFactor = (obj.robotRadius + obj.safetyMargin) / distance;
            enlargementFactor = max(1.0, enlargementFactor);
            
            % 考虑不确定性
            uncertainty = environmentMap.getUncertainty(position);
            uncertaintyFactor = 1.0 + uncertainty * 0.5;
            
            magnitude = baseMagnitude * enlargementFactor * uncertaintyFactor;
        end
        
        function sectorIndex = angleToSectorIndex(obj, angle)
            %ANGLETOSECTORINDEX 角度转换为扇区索引
            % 输入:
            %   angle - 角度 (rad)
            % 输出:
            %   sectorIndex - 扇区索引
            
            % 归一化角度到[0, 2*pi]
            normalizedAngle = obj.normalizeAngle(angle);
            if normalizedAngle < 0
                normalizedAngle = normalizedAngle + 2*pi;
            end
            
            % 计算扇区索引
            sectorIndex = floor(normalizedAngle / obj.sectorAngle) + 1;
            sectorIndex = max(1, min(obj.numSectors, sectorIndex));
        end
        
        function angle = sectorIndexToAngle(obj, sectorIndex)
            %SECTORINDEXTOANGLE 扇区索引转换为角度
            % 输入:
            %   sectorIndex - 扇区索引
            % 输出:
            %   angle - 角度 (rad)
            
            angle = (sectorIndex - 1) * obj.sectorAngle;
            
            % 转换到[-pi, pi]范围
            if angle > pi
                angle = angle - 2*pi;
            end
        end
        
        function smoothHistogram(obj)
            %SMOOTHHISTOGRAM 平滑直方图
            
            % 使用历史信息平滑
            if ~isempty(obj.smoothedHistogram) && any(obj.smoothedHistogram)
                obj.smoothedHistogram = obj.historyWeight * obj.smoothedHistogram + ...
                                      (1 - obj.historyWeight) * obj.histogram;
            else
                obj.smoothedHistogram = obj.histogram;
            end
            
            % 应用平滑滤波器
            smoothedTemp = obj.smoothedHistogram;
            
            for i = 1:obj.numSectors
                sum_val = 0;
                count = 0;
                
                % 在平滑窗口内求平均
                for j = -obj.smoothingConstant:obj.smoothingConstant
                    index = i + j;
                    
                    % 处理边界（循环）
                    if index < 1
                        index = index + obj.numSectors;
                    elseif index > obj.numSectors
                        index = index - obj.numSectors;
                    end
                    
                    sum_val = sum_val + obj.smoothedHistogram(index);
                    count = count + 1;
                end
                
                smoothedTemp(i) = sum_val / count;
            end
            
            obj.smoothedHistogram = smoothedTemp;
        end
        
        function findCandidateDirections(obj)
            %FINDCANDIDATEDIRECTIONS 寻找候选方向
            
            obj.candidateDirections = [];
            
            % 寻找低于阈值的连续扇区
            inValley = false;
            valleyStart = 0;
            
            for i = 1:obj.numSectors
                if obj.smoothedHistogram(i) < obj.threshold
                    if ~inValley
                        % 开始一个新的谷
                        inValley = true;
                        valleyStart = i;
                    end
                else
                    if inValley
                        % 结束当前谷
                        inValley = false;
                        valleyEnd = i - 1;
                        
                        % 添加谷的中心作为候选方向
                        obj.addCandidateDirection(valleyStart, valleyEnd);
                    end
                end
            end
            
            % 处理跨越边界的谷
            if inValley
                % 寻找从开始到第一个高值的谷
                for i = 1:obj.numSectors
                    if obj.smoothedHistogram(i) >= obj.threshold
                        valleyEnd = i - 1;
                        if valleyEnd >= 1
                            obj.addCandidateDirection(valleyStart, valleyEnd + obj.numSectors);
                        end
                        break;
                    end
                end
            end
        end
        
        function addCandidateDirection(obj, valleyStart, valleyEnd)
            %ADDCANDIDATEDIRECTION 添加候选方向
            % 输入:
            %   valleyStart - 谷开始索引
            %   valleyEnd - 谷结束索引
            
            % 计算谷的宽度
            if valleyEnd > obj.numSectors
                valleyWidth = (valleyEnd - obj.numSectors) + (obj.numSectors - valleyStart + 1);
            else
                valleyWidth = valleyEnd - valleyStart + 1;
            end
            
            % 只考虑足够宽的谷
            minValleyWidth = ceil(2 * obj.robotRadius / (obj.sectorAngle * obj.lookAheadDistance));
            
            if valleyWidth >= minValleyWidth
                % 计算谷的中心方向
                if valleyEnd > obj.numSectors
                    % 跨越边界的谷
                    centerIndex = mod(valleyStart + valleyWidth/2 - 1, obj.numSectors) + 1;
                else
                    centerIndex = valleyStart + valleyWidth/2;
                end
                
                centerAngle = obj.sectorIndexToAngle(round(centerIndex));
                
                % 添加到候选方向列表
                obj.candidateDirections(end+1) = centerAngle;
            end
        end
        
        function bestDirection = selectBestDirection(obj, robotPos, goalPos)
            %SELECTBESTDIRECTION 选择最佳方向
            % 输入:
            %   robotPos - 机器人位置 [x, y, theta]
            %   goalPos - 目标位置 [x, y, theta]
            % 输出:
            %   bestDirection - 最佳方向 (rad)
            
            if isempty(obj.candidateDirections)
                bestDirection = [];
                return;
            end
            
            % 计算目标方向
            targetDirection = atan2(goalPos(2) - robotPos(2), goalPos(1) - robotPos(1));
            currentDirection = robotPos(3);
            
            bestScore = -inf;
            bestDirection = obj.candidateDirections(1);
            
            % 评估每个候选方向
            for i = 1:length(obj.candidateDirections)
                direction = obj.candidateDirections(i);
                
                % 计算评分
                score = obj.calculateDirectionScore(direction, targetDirection, currentDirection);
                
                if score > bestScore
                    bestScore = score;
                    bestDirection = direction;
                end
            end
        end
        
        function score = calculateDirectionScore(obj, direction, targetDirection, currentDirection)
            %CALCULATEDIRECTIONSCORE 计算方向评分
            % 输入:
            %   direction - 候选方向
            %   targetDirection - 目标方向
            %   currentDirection - 当前方向
            % 输出:
            %   score - 方向评分
            
            score = 0;
            
            % 1. 目标方向对齐度
            targetAlignment = cos(obj.normalizeAngle(direction - targetDirection));
            score = score + obj.targetWeight * targetAlignment;
            
            % 2. 当前方向对齐度
            currentAlignment = cos(obj.normalizeAngle(direction - currentDirection));
            score = score + obj.currentWeight * currentAlignment;
            
            % 3. 前一方向连续性
            if obj.previousDirection ~= 0
                previousAlignment = cos(obj.normalizeAngle(direction - obj.previousDirection));
                score = score + obj.previousWeight * previousAlignment;
            end
            
            % 4. 转弯半径约束
            turnAngle = abs(obj.normalizeAngle(direction - currentDirection));
            if turnAngle > 0
                requiredRadius = obj.maxLinearVel / (turnAngle / obj.planningHorizon);
                if requiredRadius < obj.minTurnRadius
                    score = score - 10; % 惩罚过急转弯
                end
            end
        end
        
        function path = generatePath(obj, startPos, direction, robotState)
            %GENERATEPATH 生成路径
            % 输入:
            %   startPos - 起始位置 [x, y, theta]
            %   direction - 选择的方向 (rad)
            %   robotState - 机器人状态
            % 输出:
            %   path - 路径点数组
            
            % 计算路径参数
            numPoints = max(3, ceil(obj.planningHorizon / 0.1)); % 每0.1秒一个点
            dt = obj.planningHorizon / (numPoints - 1);
            
            % 计算角速度
            angleChange = obj.normalizeAngle(direction - startPos(3));
            angularVel = angleChange / obj.planningHorizon;
            
            % 限制角速度
            angularVel = max(-obj.maxAngularVel, min(obj.maxAngularVel, angularVel));
            
            % 计算线速度（考虑转弯时的速度调整）
            linearVel = obj.maxLinearVel * (1 - abs(angularVel) / obj.maxAngularVel * 0.5);
            
            % 生成路径点
            path(numPoints) = PathPoint([0, 0]);
            
            currentPos = startPos;
            currentTime = 0;
            
            for i = 1:numPoints
                % 计算当前速度
                if i == numPoints
                    % 最后一个点速度为0
                    velocity = [0, 0];
                else
                    velocity = [linearVel, angularVel];
                end
                
                % 创建路径点
                path(i) = PathPoint(currentPos, ...
                    'velocity', velocity, ...
                    'timestamp', currentTime, ...
                    'nodeType', obj.getNodeType(i, numPoints));
                
                % 更新位置（简单的运动学模型）
                if i < numPoints
                    currentPos(1) = currentPos(1) + linearVel * cos(currentPos(3)) * dt;
                    currentPos(2) = currentPos(2) + linearVel * sin(currentPos(3)) * dt;
                    currentPos(3) = currentPos(3) + angularVel * dt;
                    currentTime = currentTime + dt;
                end
            end
        end
        
        function path = generateStopPath(obj, startPos)
            %GENERATESTOPPATH 生成停止路径
            % 输入:
            %   startPos - 起始位置
            % 输出:
            %   path - 停止路径
            
            % 生成单点路径（停止）
            path = PathPoint(startPos, ...
                'velocity', [0, 0], ...
                'timestamp', 0, ...
                'nodeType', 'stop');
        end
        
        function isCollision = isCollision(obj, position, environmentMap)
            %ISCOLLISION 检查位置是否碰撞
            % 输入:
            %   position - 位置 [x, y, theta]
            %   environmentMap - 环境地图
            % 输出:
            %   isCollision - 是否碰撞
            
            % 检查机器人圆形区域
            center = position(1:2);
            
            % 采样机器人周围的点
            numSamples = 8;
            angles = linspace(0, 2*pi, numSamples + 1);
            angles = angles(1:end-1);
            
            for i = 1:numSamples
                angle = angles(i);
                checkPoint = center + obj.robotRadius * [cos(angle), sin(angle)];
                
                if ~environmentMap.isValidPosition(checkPoint) || ~environmentMap.isFree(checkPoint)
                    isCollision = true;
                    return;
                end
            end
            
            % 检查中心点
            if ~environmentMap.isValidPosition(center) || ~environmentMap.isFree(center)
                isCollision = true;
                return;
            end
            
            isCollision = false;
        end
        
        function minDistance = getMinObstacleDistance(obj, position, environmentMap)
            %GETMINOBSTACLEDISTANCE 获取最小障碍物距离
            % 输入:
            %   position - 位置 [x, y]
            %   environmentMap - 环境地图
            % 输出:
            %   minDistance - 最小障碍物距离
            
            minDistance = inf;
            
            % 搜索半径
            searchRadius = 2.0; % 2米搜索半径
            resolution = environmentMap.resolution;
            
            % 搜索范围
            xRange = position(1) - searchRadius:resolution:position(1) + searchRadius;
            yRange = position(2) - searchRadius:resolution:position(2) + searchRadius;
            
            for x = xRange
                for y = yRange
                    checkPos = [x, y];
                    
                    if environmentMap.isValidPosition(checkPos) && ~environmentMap.isFree(checkPos)
                        distance = norm(checkPos - position);
                        minDistance = min(minDistance, distance);
                    end
                end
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
        
        function angle = normalizeAngle(obj, angle)
            %NORMALIZEANGLE 角度归一化到[-pi, pi]
            % 输入:
            %   angle - 输入角度
            % 输出:
            %   angle - 归一化角度
            
            while angle > pi
                angle = angle - 2*pi;
            end
            while angle < -pi
                angle = angle + 2*pi;
            end
        end
        
        function info = createSuccessInfo(obj, path, planningTime, selectedDirection)
            %CREATESUCCESSINFO 创建成功信息
            % 输入:
            %   path - 规划的路径
            %   planningTime - 规划时间
            %   selectedDirection - 选择的方向
            % 输出:
            %   info - 信息结构体
            
            info = struct();
            info.success = true;
            info.planningTime = planningTime;
            info.pathLength = PathPoint.calculatePathLength(path);
            info.numWaypoints = length(path);
            info.selectedDirection = selectedDirection;
            info.numCandidates = length(obj.candidateDirections);
            info.algorithm = obj.AlgorithmName;
            info.message = 'VFH planning successful';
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
            info.selectedDirection = 0;
            info.numCandidates = 0;
            info.algorithm = obj.AlgorithmName;
            info.message = message;
        end
    end
end