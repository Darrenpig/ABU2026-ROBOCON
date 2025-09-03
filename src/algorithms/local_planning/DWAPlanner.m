classdef DWAPlanner < PathPlannerInterface
    %DWAPLANNER Dynamic Window Approach局部路径规划算法实现
    %   基于DWA算法的局部路径规划器，适用于ABU2026比赛
    %   支持动态避障和实时路径调整
    
    properties
        % 机器人参数
        maxLinearVel        % 最大线速度 (m/s)
        maxAngularVel       % 最大角速度 (rad/s)
        maxLinearAcc        % 最大线加速度 (m/s²)
        maxAngularAcc       % 最大角加速度 (rad/s²)
        
        % DWA参数
        predictTime         % 预测时间窗口 (s)
        timeStep            % 时间步长 (s)
        velocityResolution  % 速度分辨率
        
        % 评价函数权重
        headingWeight       % 朝向权重
        distanceWeight      % 距离权重
        velocityWeight      % 速度权重
        obstacleWeight      % 障碍物权重
        
        % 安全参数
        robotRadius         % 机器人半径 (m)
        safetyMargin        % 安全边距 (m)
        minObstacleDistance % 最小障碍物距离 (m)
        
        % 目标参数
        goalTolerance       % 目标容差 (m)
        goalAngleTolerance  % 目标角度容差 (rad)
        
        % 内部状态
        globalPath          % 全局路径
        currentGoalIndex    % 当前目标点索引
        lastVelocity        % 上次速度 [v, w]
    end
    
    methods
        function obj = DWAPlanner(varargin)
            %DWAPLANNER 构造函数
            % 输入:
            %   varargin - 可选参数对
            
            % 调用父类构造函数
            obj@PathPlannerInterface();
            
            % 解析输入参数
            p = inputParser;
            addParameter(p, 'maxLinearVel', 1.0, @isnumeric);
            addParameter(p, 'maxAngularVel', pi/2, @isnumeric);
            addParameter(p, 'maxLinearAcc', 2.0, @isnumeric);
            addParameter(p, 'maxAngularAcc', pi, @isnumeric);
            addParameter(p, 'predictTime', 2.0, @isnumeric);
            addParameter(p, 'timeStep', 0.1, @isnumeric);
            addParameter(p, 'velocityResolution', 0.1, @isnumeric);
            addParameter(p, 'headingWeight', 0.15, @isnumeric);
            addParameter(p, 'distanceWeight', 0.1, @isnumeric);
            addParameter(p, 'velocityWeight', 0.1, @isnumeric);
            addParameter(p, 'obstacleWeight', 0.2, @isnumeric);
            addParameter(p, 'robotRadius', 0.15, @isnumeric);
            addParameter(p, 'safetyMargin', 0.05, @isnumeric);
            addParameter(p, 'goalTolerance', 0.1, @isnumeric);
            addParameter(p, 'goalAngleTolerance', pi/6, @isnumeric);
            
            parse(p, varargin{:});
            
            % 设置属性
            obj.AlgorithmName = 'DWA';
            obj.AlgorithmType = 'local';
            
            % 机器人参数
            obj.maxLinearVel = p.Results.maxLinearVel;
            obj.maxAngularVel = p.Results.maxAngularVel;
            obj.maxLinearAcc = p.Results.maxLinearAcc;
            obj.maxAngularAcc = p.Results.maxAngularAcc;
            
            % DWA参数
            obj.predictTime = p.Results.predictTime;
            obj.timeStep = p.Results.timeStep;
            obj.velocityResolution = p.Results.velocityResolution;
            
            % 评价函数权重
            obj.headingWeight = p.Results.headingWeight;
            obj.distanceWeight = p.Results.distanceWeight;
            obj.velocityWeight = p.Results.velocityWeight;
            obj.obstacleWeight = p.Results.obstacleWeight;
            
            % 安全参数
            obj.robotRadius = p.Results.robotRadius;
            obj.safetyMargin = p.Results.safetyMargin;
            obj.minObstacleDistance = obj.robotRadius + obj.safetyMargin;
            
            % 目标参数
            obj.goalTolerance = p.Results.goalTolerance;
            obj.goalAngleTolerance = p.Results.goalAngleTolerance;
            
            % 初始化内部状态
            obj.globalPath = [];
            obj.currentGoalIndex = 1;
            obj.lastVelocity = [0, 0];
        end
        
        function [path, info] = planPath(obj, startPos, goalPos, environmentMap, robotState)
            %PLANPATH 规划局部路径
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
                obj.globalPath = goalPos;
                localGoal = obj.getLocalGoal(startPos);
            elseif size(goalPos, 1) > 1
                % 如果输入是路径点数组
                obj.globalPath = goalPos;
                localGoal = obj.getLocalGoal(startPos);
            else
                % 如果输入是单个目标点
                localGoal = goalPos;
            end
            
            % 获取当前速度
            if nargin > 4 && ~isempty(robotState)
                currentVel = [robotState.linearVelocity, robotState.angularVelocity];
            else
                currentVel = obj.lastVelocity;
            end
            
            % 计算动态窗口
            dynamicWindow = obj.calculateDynamicWindow(currentVel);
            
            % 生成速度候选
            velocityCandidates = obj.generateVelocityCandidates(dynamicWindow);
            
            % 评价速度候选
            [bestVelocity, bestScore] = obj.evaluateVelocities(velocityCandidates, startPos, localGoal, environmentMap);
            
            % 生成轨迹
            if ~isempty(bestVelocity)
                trajectory = obj.generateTrajectory(startPos, bestVelocity);
                path = obj.trajectoryToPathPoints(trajectory, startPos);
                obj.lastVelocity = bestVelocity;
                
                % 创建成功信息
                info = obj.createSuccessInfo(path, bestScore, bestVelocity, toc(startTime));
            else
                % 紧急停车
                path = obj.generateEmergencyStop(startPos);
                obj.lastVelocity = [0, 0];
                
                % 创建失败信息
                info = obj.createFailureInfo('No safe velocity found', toc(startTime));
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
            
            % 检查每个路径点的碰撞
            for i = 1:length(path)
                point = path(i);
                
                % 检查机器人在该位置是否与障碍物碰撞
                if obj.isCollision(point.position, environmentMap)
                    isValid = false;
                    obj.logMessage(sprintf('Path point %d causes collision', i), 'warning');
                    return;
                end
            end
            
            % 检查速度约束
            for i = 2:length(path)
                prevPoint = path(i-1);
                currPoint = path(i);
                
                % 计算速度
                dt = currPoint.timestamp - prevPoint.timestamp;
                if dt > 0
                    velocity = currPoint.velocity;
                    
                    % 检查速度限制
                    if abs(velocity(1)) > obj.maxLinearVel || abs(velocity(2)) > obj.maxAngularVel
                        isValid = false;
                        obj.logMessage(sprintf('Path point %d exceeds velocity limits', i), 'warning');
                        return;
                    end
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
            
            % 时间代价
            if length(path) > 1
                totalTime = path(end).timestamp - path(1).timestamp;
                cost = cost + totalTime;
            end
            
            % 距离代价
            pathLength = PathPoint.calculatePathLength(path);
            cost = cost + pathLength * 0.1;
            
            % 速度变化代价
            for i = 2:length(path)
                prevVel = path(i-1).velocity;
                currVel = path(i).velocity;
                
                velChange = norm(currVel - prevVel);
                cost = cost + velChange * 0.05;
            end
            
            % 障碍物接近代价
            for i = 1:length(path)
                point = path(i);
                obstacleDistance = obj.getMinObstacleDistance(point.position, environmentMap);
                
                if obstacleDistance < obj.minObstacleDistance * 2
                    proximityCost = (obj.minObstacleDistance * 2 - obstacleDistance) / obj.minObstacleDistance;
                    cost = cost + proximityCost * 0.2;
                end
            end
        end
        
        function resetPlanner(obj)
            %RESETPLANNER 重置规划器状态
            obj.globalPath = [];
            obj.currentGoalIndex = 1;
            obj.lastVelocity = [0, 0];
        end
        
        function setGlobalPath(obj, globalPath)
            %SETGLOBALPATH 设置全局路径
            % 输入:
            %   globalPath - 全局路径点数组
            
            obj.globalPath = globalPath;
            obj.currentGoalIndex = 1;
        end
        
        function localGoal = getLocalGoal(obj, currentPos)
            %GETLOCALGOAL 获取局部目标点
            % 输入:
            %   currentPos - 当前位置 [x, y, theta]
            % 输出:
            %   localGoal - 局部目标点 [x, y, theta]
            
            if isempty(obj.globalPath)
                localGoal = currentPos; % 如果没有全局路径，保持当前位置
                return;
            end
            
            % 找到最近的路径点
            distances = zeros(length(obj.globalPath), 1);
            for i = 1:length(obj.globalPath)
                pathPoint = obj.globalPath(i);
                distances(i) = norm(pathPoint.position(1:2) - currentPos(1:2));
            end
            
            [~, closestIndex] = min(distances);
            
            % 选择前瞻距离内的目标点
            lookAheadDistance = 1.0; % 1米前瞻距离
            
            for i = closestIndex:length(obj.globalPath)
                pathPoint = obj.globalPath(i);
                distance = norm(pathPoint.position(1:2) - currentPos(1:2));
                
                if distance >= lookAheadDistance
                    obj.currentGoalIndex = i;
                    localGoal = pathPoint.position;
                    return;
                end
            end
            
            % 如果没有找到合适的前瞻点，使用最后一个点
            obj.currentGoalIndex = length(obj.globalPath);
            localGoal = obj.globalPath(end).position;
        end
        
        function dynamicWindow = calculateDynamicWindow(obj, currentVel)
            %CALCULATEDYNAMICWINDOW 计算动态窗口
            % 输入:
            %   currentVel - 当前速度 [v, w]
            % 输出:
            %   dynamicWindow - 动态窗口 [v_min, v_max, w_min, w_max]
            
            % 机器人能力限制
            v_min = -obj.maxLinearVel;
            v_max = obj.maxLinearVel;
            w_min = -obj.maxAngularVel;
            w_max = obj.maxAngularVel;
            
            % 动态约束（基于当前速度和加速度限制）
            dt = obj.timeStep;
            
            v_dyn_min = currentVel(1) - obj.maxLinearAcc * dt;
            v_dyn_max = currentVel(1) + obj.maxLinearAcc * dt;
            w_dyn_min = currentVel(2) - obj.maxAngularAcc * dt;
            w_dyn_max = currentVel(2) + obj.maxAngularAcc * dt;
            
            % 取交集
            v_min = max(v_min, v_dyn_min);
            v_max = min(v_max, v_dyn_max);
            w_min = max(w_min, w_dyn_min);
            w_max = min(w_max, w_dyn_max);
            
            dynamicWindow = [v_min, v_max, w_min, w_max];
        end
        
        function velocities = generateVelocityCandidates(obj, dynamicWindow)
            %GENERATEVELOCITYCANDIDATES 生成速度候选
            % 输入:
            %   dynamicWindow - 动态窗口
            % 输出:
            %   velocities - 速度候选矩阵 [v, w]
            
            v_min = dynamicWindow(1);
            v_max = dynamicWindow(2);
            w_min = dynamicWindow(3);
            w_max = dynamicWindow(4);
            
            % 生成速度网格
            v_range = v_min:obj.velocityResolution:v_max;
            w_range = w_min:obj.velocityResolution:w_max;
            
            % 确保至少有停车选项
            if ~any(abs(v_range) < obj.velocityResolution/2)
                v_range = [v_range, 0];
            end
            if ~any(abs(w_range) < obj.velocityResolution/2)
                w_range = [w_range, 0];
            end
            
            % 生成所有组合
            [V, W] = meshgrid(v_range, w_range);
            velocities = [V(:), W(:)];
        end
        
        function [bestVelocity, bestScore] = evaluateVelocities(obj, velocities, currentPos, goalPos, environmentMap)
            %EVALUATEVELOCITIES 评价速度候选
            % 输入:
            %   velocities - 速度候选矩阵
            %   currentPos - 当前位置
            %   goalPos - 目标位置
            %   environmentMap - 环境地图
            % 输出:
            %   bestVelocity - 最佳速度
            %   bestScore - 最佳得分
            
            bestVelocity = [];
            bestScore = -inf;
            
            for i = 1:size(velocities, 1)
                velocity = velocities(i, :);
                
                % 生成轨迹
                trajectory = obj.generateTrajectory(currentPos, velocity);
                
                % 检查碰撞
                if obj.isTrajectoryCollisionFree(trajectory, environmentMap)
                    % 计算评价函数
                    score = obj.evaluateTrajectory(trajectory, goalPos, velocity, environmentMap);
                    
                    if score > bestScore
                        bestScore = score;
                        bestVelocity = velocity;
                    end
                end
            end
        end
        
        function trajectory = generateTrajectory(obj, startPos, velocity)
            %GENERATETRAJECTORY 生成轨迹
            % 输入:
            %   startPos - 起始位置 [x, y, theta]
            %   velocity - 速度 [v, w]
            % 输出:
            %   trajectory - 轨迹点矩阵 [x, y, theta, t]
            
            v = velocity(1);
            w = velocity(2);
            
            numSteps = ceil(obj.predictTime / obj.timeStep);
            trajectory = zeros(numSteps + 1, 4);
            
            % 初始状态
            x = startPos(1);
            y = startPos(2);
            theta = startPos(3);
            t = 0;
            
            trajectory(1, :) = [x, y, theta, t];
            
            % 生成轨迹点
            for i = 2:numSteps + 1
                % 运动模型积分
                if abs(w) < 1e-6
                    % 直线运动
                    x = x + v * obj.timeStep * cos(theta);
                    y = y + v * obj.timeStep * sin(theta);
                else
                    % 圆弧运动
                    R = v / w; % 转弯半径
                    
                    % 计算新位置
                    x_new = x + R * (sin(theta + w * obj.timeStep) - sin(theta));
                    y_new = y - R * (cos(theta + w * obj.timeStep) - cos(theta));
                    theta_new = theta + w * obj.timeStep;
                    
                    x = x_new;
                    y = y_new;
                    theta = theta_new;
                end
                
                t = t + obj.timeStep;
                trajectory(i, :) = [x, y, theta, t];
            end
        end
        
        function isCollisionFree = isTrajectoryCollisionFree(obj, trajectory, environmentMap)
            %ISTRAJECTORYCOLLISIONFREE 检查轨迹是否无碰撞
            % 输入:
            %   trajectory - 轨迹点矩阵
            %   environmentMap - 环境地图
            % 输出:
            %   isCollisionFree - 是否无碰撞
            
            for i = 1:size(trajectory, 1)
                position = trajectory(i, 1:3);
                
                if obj.isCollision(position, environmentMap)
                    isCollisionFree = false;
                    return;
                end
            end
            
            isCollisionFree = true;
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
        
        function score = evaluateTrajectory(obj, trajectory, goalPos, velocity, environmentMap)
            %EVALUATETRAJECTORY 评价轨迹
            % 输入:
            %   trajectory - 轨迹点矩阵
            %   goalPos - 目标位置
            %   velocity - 速度
            %   environmentMap - 环境地图
            % 输出:
            %   score - 轨迹得分
            
            % 轨迹终点
            endPoint = trajectory(end, 1:3);
            
            % 1. 朝向得分（与目标方向的一致性）
            goalDirection = atan2(goalPos(2) - endPoint(2), goalPos(1) - endPoint(1));
            headingError = abs(obj.normalizeAngle(endPoint(3) - goalDirection));
            headingScore = (pi - headingError) / pi;
            
            % 2. 距离得分（与目标的距离）
            distance = norm(endPoint(1:2) - goalPos(1:2));
            maxDistance = 5.0; % 最大考虑距离
            distanceScore = max(0, (maxDistance - distance) / maxDistance);
            
            % 3. 速度得分（鼓励较高的前进速度）
            velocityScore = velocity(1) / obj.maxLinearVel;
            
            % 4. 障碍物得分（与障碍物的距离）
            minObstacleDistance = inf;
            for i = 1:size(trajectory, 1)
                pos = trajectory(i, 1:2);
                obstacleDistance = obj.getMinObstacleDistance(pos, environmentMap);
                minObstacleDistance = min(minObstacleDistance, obstacleDistance);
            end
            
            if minObstacleDistance < obj.minObstacleDistance
                obstacleScore = 0; % 太接近障碍物
            else
                obstacleScore = min(1, minObstacleDistance / (obj.minObstacleDistance * 2));
            end
            
            % 综合得分
            score = obj.headingWeight * headingScore + ...
                   obj.distanceWeight * distanceScore + ...
                   obj.velocityWeight * velocityScore + ...
                   obj.obstacleWeight * obstacleScore;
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
        
        function pathPoints = trajectoryToPathPoints(obj, trajectory, startPos)
            %TRAJECTORYTOPATHPOINTS 轨迹转换为路径点
            % 输入:
            %   trajectory - 轨迹点矩阵
            %   startPos - 起始位置
            % 输出:
            %   pathPoints - PathPoint对象数组
            
            n = size(trajectory, 1);
            pathPoints(n) = PathPoint([0, 0]);
            
            for i = 1:n
                position = trajectory(i, 1:3);
                timestamp = trajectory(i, 4);
                
                % 计算速度
                if i < n
                    nextPos = trajectory(i+1, 1:3);
                    dt = trajectory(i+1, 4) - timestamp;
                    
                    if dt > 0
                        linearVel = norm(nextPos(1:2) - position(1:2)) / dt;
                        angularVel = obj.normalizeAngle(nextPos(3) - position(3)) / dt;
                        velocity = [linearVel, angularVel];
                    else
                        velocity = [0, 0];
                    end
                else
                    velocity = [0, 0];
                end
                
                % 创建路径点
                pathPoints(i) = PathPoint(position, ...
                    'velocity', velocity, ...
                    'timestamp', timestamp, ...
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
        
        function emergencyPath = generateEmergencyStop(obj, currentPos)
            %GENERATEEMERGENCYSTOP 生成紧急停车路径
            % 输入:
            %   currentPos - 当前位置
            % 输出:
            %   emergencyPath - 紧急停车路径
            
            % 创建单点停车路径
            emergencyPath = PathPoint(currentPos, ...
                'velocity', [0, 0], ...
                'timestamp', 0, ...
                'nodeType', 'emergency_stop');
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
        
        function info = createSuccessInfo(obj, path, score, velocity, planningTime)
            %CREATESUCCESSINFO 创建成功信息
            % 输入:
            %   path - 规划的路径
            %   score - 轨迹得分
            %   velocity - 选择的速度
            %   planningTime - 规划时间
            % 输出:
            %   info - 信息结构体
            
            info = struct();
            info.success = true;
            info.planningTime = planningTime;
            info.pathLength = PathPoint.calculatePathLength(path);
            info.numWaypoints = length(path);
            info.selectedVelocity = velocity;
            info.trajectoryScore = score;
            info.algorithm = obj.AlgorithmName;
            info.message = 'Local path planning successful';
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
            info.selectedVelocity = [0, 0];
            info.trajectoryScore = -inf;
            info.algorithm = obj.AlgorithmName;
            info.message = message;
        end
    end
end