classdef TEBPlanner < PathPlannerInterface
    %TEBPLANNER Timed Elastic Band局部路径规划算法实现
    %   基于TEB算法的局部路径规划器，适用于ABU2026比赛
    %   支持时间最优轨迹规划和动态避障
    
    properties
        % 机器人参数
        maxLinearVel        % 最大线速度 (m/s)
        maxAngularVel       % 最大角速度 (rad/s)
        maxLinearAcc        % 最大线加速度 (m/s²)
        maxAngularAcc       % 最大角加速度 (rad/s²)
        
        % TEB参数
        numPoses            % 轨迹姿态点数量
        minSamples          % 最小采样点数
        maxSamples          % 最大采样点数
        dtRef               % 参考时间间隔
        dtHysteresis        % 时间间隔滞后
        
        % 优化参数
        maxIterations       % 最大优化迭代次数
        optimizationTol     % 优化容差
        penaltyEpsilon      % 惩罚函数参数
        
        % 权重参数
        weightOptimalTime   % 时间最优权重
        weightObstacle      % 障碍物权重
        weightViaPoint      % 路径点权重
        weightKinematics    % 运动学权重
        weightDynamics      % 动力学权重
        
        % 安全参数
        robotRadius         % 机器人半径 (m)
        safetyMargin        % 安全边距 (m)
        minObstacleDistance % 最小障碍物距离 (m)
        
        % 内部状态
        poses               % 当前轨迹姿态
        timeDiffs           % 时间间隔
        globalPath          % 全局路径参考
        obstacles           % 障碍物列表
    end
    
    methods
        function obj = TEBPlanner(varargin)
            %TEBPLANNER 构造函数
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
            addParameter(p, 'numPoses', 10, @isnumeric);
            addParameter(p, 'minSamples', 3, @isnumeric);
            addParameter(p, 'maxSamples', 50, @isnumeric);
            addParameter(p, 'dtRef', 0.3, @isnumeric);
            addParameter(p, 'dtHysteresis', 0.1, @isnumeric);
            addParameter(p, 'maxIterations', 100, @isnumeric);
            addParameter(p, 'optimizationTol', 1e-3, @isnumeric);
            addParameter(p, 'penaltyEpsilon', 0.1, @isnumeric);
            addParameter(p, 'weightOptimalTime', 1.0, @isnumeric);
            addParameter(p, 'weightObstacle', 50.0, @isnumeric);
            addParameter(p, 'weightViaPoint', 1.0, @isnumeric);
            addParameter(p, 'weightKinematics', 1.0, @isnumeric);
            addParameter(p, 'weightDynamics', 1.0, @isnumeric);
            addParameter(p, 'robotRadius', 0.15, @isnumeric);
            addParameter(p, 'safetyMargin', 0.05, @isnumeric);
            
            parse(p, varargin{:});
            
            % 设置属性
            obj.AlgorithmName = 'TEB';
            obj.AlgorithmType = 'local';
            
            % 机器人参数
            obj.maxLinearVel = p.Results.maxLinearVel;
            obj.maxAngularVel = p.Results.maxAngularVel;
            obj.maxLinearAcc = p.Results.maxLinearAcc;
            obj.maxAngularAcc = p.Results.maxAngularAcc;
            
            % TEB参数
            obj.numPoses = p.Results.numPoses;
            obj.minSamples = p.Results.minSamples;
            obj.maxSamples = p.Results.maxSamples;
            obj.dtRef = p.Results.dtRef;
            obj.dtHysteresis = p.Results.dtHysteresis;
            
            % 优化参数
            obj.maxIterations = p.Results.maxIterations;
            obj.optimizationTol = p.Results.optimizationTol;
            obj.penaltyEpsilon = p.Results.penaltyEpsilon;
            
            % 权重参数
            obj.weightOptimalTime = p.Results.weightOptimalTime;
            obj.weightObstacle = p.Results.weightObstacle;
            obj.weightViaPoint = p.Results.weightViaPoint;
            obj.weightKinematics = p.Results.weightKinematics;
            obj.weightDynamics = p.Results.weightDynamics;
            
            % 安全参数
            obj.robotRadius = p.Results.robotRadius;
            obj.safetyMargin = p.Results.safetyMargin;
            obj.minObstacleDistance = obj.robotRadius + obj.safetyMargin;
            
            % 初始化内部状态
            obj.poses = [];
            obj.timeDiffs = [];
            obj.globalPath = [];
            obj.obstacles = [];
        end
        
        function [path, info] = planPath(obj, startPos, goalPos, environmentMap, robotState)
            %PLANPATH 规划时间弹性带路径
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
                localGoal = obj.extractLocalGoal(startPos, goalPos);
            elseif size(goalPos, 1) > 1
                % 如果输入是路径点数组
                obj.globalPath = goalPos;
                localGoal = obj.extractLocalGoal(startPos, goalPos);
            else
                % 如果输入是单个目标点
                localGoal = goalPos;
            end
            
            % 提取障碍物信息
            obj.extractObstacles(environmentMap);
            
            % 初始化轨迹
            obj.initializeTrajectory(startPos, localGoal);
            
            % 优化轨迹
            success = obj.optimizeTrajectory();
            
            if success
                % 转换为路径点
                path = obj.trajectoryToPathPoints();
                
                % 创建成功信息
                info = obj.createSuccessInfo(path, toc(startTime));
            else
                % 生成备用路径
                path = obj.generateFallbackPath(startPos, localGoal);
                
                % 创建失败信息
                info = obj.createFailureInfo('TEB optimization failed', toc(startTime));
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
            
            % 检查运动学约束
            for i = 2:length(path)
                prevPoint = path(i-1);
                currPoint = path(i);
                
                % 检查速度约束
                velocity = currPoint.velocity;
                if abs(velocity(1)) > obj.maxLinearVel || abs(velocity(2)) > obj.maxAngularVel
                    isValid = false;
                    obj.logMessage(sprintf('Path point %d exceeds velocity limits', i), 'warning');
                    return;
                end
                
                % 检查加速度约束
                if i > 2
                    prevVel = prevPoint.velocity;
                    dt = currPoint.timestamp - prevPoint.timestamp;
                    
                    if dt > 0
                        linearAcc = abs(velocity(1) - prevVel(1)) / dt;
                        angularAcc = abs(velocity(2) - prevVel(2)) / dt;
                        
                        if linearAcc > obj.maxLinearAcc || angularAcc > obj.maxAngularAcc
                            isValid = false;
                            obj.logMessage(sprintf('Path point %d exceeds acceleration limits', i), 'warning');
                            return;
                        end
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
                cost = cost + totalTime * obj.weightOptimalTime;
            end
            
            % 障碍物代价
            for i = 1:length(path)
                point = path(i);
                obstacleDistance = obj.getMinObstacleDistance(point.position(1:2), environmentMap);
                
                if obstacleDistance < obj.minObstacleDistance
                    obstacleCost = obj.weightObstacle * (obj.minObstacleDistance - obstacleDistance)^2;
                    cost = cost + obstacleCost;
                end
            end
            
            % 运动学代价
            for i = 2:length(path)
                prevPoint = path(i-1);
                currPoint = path(i);
                
                % 速度变化代价
                velChange = norm(currPoint.velocity - prevPoint.velocity);
                cost = cost + velChange * obj.weightKinematics * 0.1;
            end
            
            % 动力学代价
            for i = 3:length(path)
                prevPoint = path(i-2);
                currPoint = path(i-1);
                nextPoint = path(i);
                
                % 加速度代价
                dt1 = currPoint.timestamp - prevPoint.timestamp;
                dt2 = nextPoint.timestamp - currPoint.timestamp;
                
                if dt1 > 0 && dt2 > 0
                    acc1 = (currPoint.velocity - prevPoint.velocity) / dt1;
                    acc2 = (nextPoint.velocity - currPoint.velocity) / dt2;
                    
                    accChange = norm(acc2 - acc1);
                    cost = cost + accChange * obj.weightDynamics * 0.01;
                end
            end
        end
        
        function resetPlanner(obj)
            %RESETPLANNER 重置规划器状态
            obj.poses = [];
            obj.timeDiffs = [];
            obj.globalPath = [];
            obj.obstacles = [];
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
            lookAheadDistance = 2.0; % 2米前瞻距离
            
            for i = closestIndex:length(globalPath)
                pathPoint = globalPath(i);
                distance = norm(pathPoint.position(1:2) - startPos(1:2));
                
                if distance >= lookAheadDistance
                    localGoal = pathPoint.position;
                    return;
                end
            end
            
            % 如果没有找到合适的前瞻点，使用最后一个点
            localGoal = globalPath(end).position;
        end
        
        function extractObstacles(obj, environmentMap)
            %EXTRACTOBSTACLES 提取障碍物信息
            % 输入:
            %   environmentMap - 环境地图
            
            obj.obstacles = [];
            
            % 简化：将占用的栅格点作为点障碍物
            % 在实际应用中，可以使用更复杂的障碍物表示
            
            % 获取地图范围
            mapSize = environmentMap.mapSize;
            resolution = environmentMap.resolution;
            
            % 采样障碍物点
            sampleStep = max(1, round(0.1 / resolution)); % 每10cm采样一次
            
            obstacleCount = 0;
            for i = 1:sampleStep:mapSize(1)
                for j = 1:sampleStep:mapSize(2)
                    % 转换为世界坐标
                    worldPos = environmentMap.gridToWorld([i, j]);
                    
                    if ~environmentMap.isFree(worldPos)
                        obstacleCount = obstacleCount + 1;
                        obj.obstacles(obstacleCount, :) = worldPos;
                        
                        % 限制障碍物数量以提高性能
                        if obstacleCount >= 1000
                            return;
                        end
                    end
                end
            end
        end
        
        function initializeTrajectory(obj, startPos, goalPos)
            %INITIALIZETRAJECTORY 初始化轨迹
            % 输入:
            %   startPos - 起始位置
            %   goalPos - 目标位置
            
            % 计算直线距离
            distance = norm(goalPos(1:2) - startPos(1:2));
            
            % 调整姿态点数量
            obj.numPoses = max(obj.minSamples, min(obj.maxSamples, ceil(distance / 0.5)));
            
            % 初始化姿态点（直线插值）
            obj.poses = zeros(obj.numPoses, 3);
            for i = 1:obj.numPoses
                t = (i - 1) / (obj.numPoses - 1);
                
                % 位置插值
                obj.poses(i, 1:2) = (1 - t) * startPos(1:2) + t * goalPos(1:2);
                
                % 朝向插值
                startTheta = startPos(3);
                goalTheta = goalPos(3);
                
                % 处理角度跳跃
                angleDiff = goalTheta - startTheta;
                while angleDiff > pi
                    angleDiff = angleDiff - 2*pi;
                end
                while angleDiff < -pi
                    angleDiff = angleDiff + 2*pi;
                end
                
                obj.poses(i, 3) = startTheta + t * angleDiff;
            end
            
            % 初始化时间间隔
            obj.timeDiffs = ones(obj.numPoses - 1, 1) * obj.dtRef;
        end
        
        function success = optimizeTrajectory(obj)
            %OPTIMIZETRAJECTORY 优化轨迹
            % 输出:
            %   success - 优化是否成功
            
            success = false;
            
            % 优化变量：[poses(2:end-1, :), timeDiffs]
            % 固定起点和终点姿态
            
            prevCost = inf;
            
            for iter = 1:obj.maxIterations
                % 计算当前代价
                currentCost = obj.calculateTEBCost();
                
                % 检查收敛
                if abs(prevCost - currentCost) < obj.optimizationTol
                    success = true;
                    break;
                end
                
                % 计算梯度并更新
                obj.updateTrajectory();
                
                prevCost = currentCost;
            end
            
            % 检查最终轨迹的可行性
            if success
                success = obj.isTrajectoryFeasible();
            end
        end
        
        function cost = calculateTEBCost(obj)
            %CALCULATETEBCOST 计算TEB代价函数
            % 输出:
            %   cost - 总代价
            
            cost = 0;
            
            % 1. 时间最优代价
            totalTime = sum(obj.timeDiffs);
            cost = cost + obj.weightOptimalTime * totalTime;
            
            % 2. 障碍物代价
            for i = 1:obj.numPoses
                pose = obj.poses(i, :);
                obstacleCost = obj.calculateObstacleCost(pose);
                cost = cost + obj.weightObstacle * obstacleCost;
            end
            
            % 3. 路径点代价（与全局路径的偏差）
            if ~isempty(obj.globalPath)
                for i = 1:obj.numPoses
                    pose = obj.poses(i, :);
                    viaPointCost = obj.calculateViaPointCost(pose);
                    cost = cost + obj.weightViaPoint * viaPointCost;
                end
            end
            
            % 4. 运动学代价
            for i = 1:obj.numPoses - 1
                kinematicCost = obj.calculateKinematicCost(i);
                cost = cost + obj.weightKinematics * kinematicCost;
            end
            
            % 5. 动力学代价
            for i = 1:obj.numPoses - 2
                dynamicCost = obj.calculateDynamicCost(i);
                cost = cost + obj.weightDynamics * dynamicCost;
            end
        end
        
        function obstacleCost = calculateObstacleCost(obj, pose)
            %CALCULATEOBSTACLECOST 计算障碍物代价
            % 输入:
            %   pose - 姿态 [x, y, theta]
            % 输出:
            %   obstacleCost - 障碍物代价
            
            obstacleCost = 0;
            
            if isempty(obj.obstacles)
                return;
            end
            
            % 计算到所有障碍物的最小距离
            distances = sqrt(sum((obj.obstacles - pose(1:2)).^2, 2));
            minDistance = min(distances);
            
            % 使用惩罚函数
            if minDistance < obj.minObstacleDistance
                obstacleCost = (obj.minObstacleDistance - minDistance)^2;
            else
                % 使用指数衰减
                obstacleCost = exp(-minDistance / obj.minObstacleDistance) * 0.1;
            end
        end
        
        function viaPointCost = calculateViaPointCost(obj, pose)
            %CALCULATEVIAPOINTCOST 计算路径点代价
            % 输入:
            %   pose - 姿态 [x, y, theta]
            % 输出:
            %   viaPointCost - 路径点代价
            
            viaPointCost = 0;
            
            if isempty(obj.globalPath)
                return;
            end
            
            % 找到最近的全局路径点
            distances = zeros(length(obj.globalPath), 1);
            for i = 1:length(obj.globalPath)
                pathPoint = obj.globalPath(i);
                distances(i) = norm(pathPoint.position(1:2) - pose(1:2));
            end
            
            minDistance = min(distances);
            viaPointCost = minDistance^2;
        end
        
        function kinematicCost = calculateKinematicCost(obj, index)
            %CALCULATEKINEMATICCOST 计算运动学代价
            % 输入:
            %   index - 姿态索引
            % 输出:
            %   kinematicCost - 运动学代价
            
            pose1 = obj.poses(index, :);
            pose2 = obj.poses(index + 1, :);
            dt = obj.timeDiffs(index);
            
            % 计算速度
            linearVel = norm(pose2(1:2) - pose1(1:2)) / dt;
            angularVel = abs(obj.normalizeAngle(pose2(3) - pose1(3))) / dt;
            
            kinematicCost = 0;
            
            % 速度限制惩罚
            if linearVel > obj.maxLinearVel
                kinematicCost = kinematicCost + (linearVel - obj.maxLinearVel)^2;
            end
            
            if angularVel > obj.maxAngularVel
                kinematicCost = kinematicCost + (angularVel - obj.maxAngularVel)^2;
            end
        end
        
        function dynamicCost = calculateDynamicCost(obj, index)
            %CALCULATEDYNAMICCOST 计算动力学代价
            % 输入:
            %   index - 姿态索引
            % 输出:
            %   dynamicCost - 动力学代价
            
            pose1 = obj.poses(index, :);
            pose2 = obj.poses(index + 1, :);
            pose3 = obj.poses(index + 2, :);
            dt1 = obj.timeDiffs(index);
            dt2 = obj.timeDiffs(index + 1);
            
            % 计算加速度
            vel1 = (pose2(1:2) - pose1(1:2)) / dt1;
            vel2 = (pose3(1:2) - pose2(1:2)) / dt2;
            
            linearAcc = norm(vel2 - vel1) / ((dt1 + dt2) / 2);
            
            omega1 = obj.normalizeAngle(pose2(3) - pose1(3)) / dt1;
            omega2 = obj.normalizeAngle(pose3(3) - pose2(3)) / dt2;
            
            angularAcc = abs(omega2 - omega1) / ((dt1 + dt2) / 2);
            
            dynamicCost = 0;
            
            % 加速度限制惩罚
            if linearAcc > obj.maxLinearAcc
                dynamicCost = dynamicCost + (linearAcc - obj.maxLinearAcc)^2;
            end
            
            if angularAcc > obj.maxAngularAcc
                dynamicCost = dynamicCost + (angularAcc - obj.maxAngularAcc)^2;
            end
        end
        
        function updateTrajectory(obj)
            %UPDATETRAJECTORY 更新轨迹（简化的梯度下降）
            
            learningRate = 0.01;
            
            % 计算数值梯度并更新姿态点（除了起点和终点）
            for i = 2:obj.numPoses - 1
                for j = 1:3 % x, y, theta
                    % 前向差分
                    originalValue = obj.poses(i, j);
                    
                    obj.poses(i, j) = originalValue + obj.penaltyEpsilon;
                    costPlus = obj.calculateTEBCost();
                    
                    obj.poses(i, j) = originalValue - obj.penaltyEpsilon;
                    costMinus = obj.calculateTEBCost();
                    
                    % 恢复原值
                    obj.poses(i, j) = originalValue;
                    
                    % 计算梯度
                    gradient = (costPlus - costMinus) / (2 * obj.penaltyEpsilon);
                    
                    % 更新
                    obj.poses(i, j) = obj.poses(i, j) - learningRate * gradient;
                end
            end
            
            % 更新时间间隔
            for i = 1:length(obj.timeDiffs)
                originalValue = obj.timeDiffs(i);
                
                obj.timeDiffs(i) = originalValue + obj.penaltyEpsilon;
                costPlus = obj.calculateTEBCost();
                
                obj.timeDiffs(i) = originalValue - obj.penaltyEpsilon;
                costMinus = obj.calculateTEBCost();
                
                % 恢复原值
                obj.timeDiffs(i) = originalValue;
                
                % 计算梯度
                gradient = (costPlus - costMinus) / (2 * obj.penaltyEpsilon);
                
                % 更新（确保时间间隔为正）
                newValue = obj.timeDiffs(i) - learningRate * gradient;
                obj.timeDiffs(i) = max(0.01, newValue); % 最小时间间隔
            end
        end
        
        function feasible = isTrajectoryFeasible(obj)
            %ISTRAJECTORYFEASIBLE 检查轨迹可行性
            % 输出:
            %   feasible - 轨迹是否可行
            
            feasible = true;
            
            % 检查碰撞
            for i = 1:obj.numPoses
                pose = obj.poses(i, :);
                
                if obj.isCollisionPose(pose)
                    feasible = false;
                    return;
                end
            end
            
            % 检查运动学约束
            for i = 1:obj.numPoses - 1
                pose1 = obj.poses(i, :);
                pose2 = obj.poses(i + 1, :);
                dt = obj.timeDiffs(i);
                
                linearVel = norm(pose2(1:2) - pose1(1:2)) / dt;
                angularVel = abs(obj.normalizeAngle(pose2(3) - pose1(3))) / dt;
                
                if linearVel > obj.maxLinearVel * 1.1 || angularVel > obj.maxAngularVel * 1.1
                    feasible = false;
                    return;
                end
            end
        end
        
        function isCollision = isCollisionPose(obj, pose)
            %ISCOLLISIONPOSE 检查姿态是否碰撞
            % 输入:
            %   pose - 姿态 [x, y, theta]
            % 输出:
            %   isCollision - 是否碰撞
            
            if isempty(obj.obstacles)
                isCollision = false;
                return;
            end
            
            % 计算到所有障碍物的距离
            distances = sqrt(sum((obj.obstacles - pose(1:2)).^2, 2));
            minDistance = min(distances);
            
            isCollision = minDistance < obj.minObstacleDistance;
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
        
        function pathPoints = trajectoryToPathPoints(obj)
            %TRAJECTORYTOPATHPOINTS 轨迹转换为路径点
            % 输出:
            %   pathPoints - PathPoint对象数组
            
            n = obj.numPoses;
            pathPoints(n) = PathPoint([0, 0]);
            
            currentTime = 0;
            
            for i = 1:n
                pose = obj.poses(i, :);
                
                % 计算速度
                if i < n
                    nextPose = obj.poses(i + 1, :);
                    dt = obj.timeDiffs(i);
                    
                    linearVel = norm(nextPose(1:2) - pose(1:2)) / dt;
                    angularVel = obj.normalizeAngle(nextPose(3) - pose(3)) / dt;
                    velocity = [linearVel, angularVel];
                else
                    velocity = [0, 0];
                end
                
                % 创建路径点
                pathPoints(i) = PathPoint(pose, ...
                    'velocity', velocity, ...
                    'timestamp', currentTime, ...
                    'nodeType', obj.getNodeType(i, n));
                
                % 更新时间
                if i < n
                    currentTime = currentTime + obj.timeDiffs(i);
                end
            end
        end
        
        function fallbackPath = generateFallbackPath(obj, startPos, goalPos)
            %GENERATEFALLBACKPATH 生成备用路径
            % 输入:
            %   startPos - 起始位置
            %   goalPos - 目标位置
            % 输出:
            %   fallbackPath - 备用路径
            
            % 生成简单的直线路径
            numPoints = 5;
            fallbackPath(numPoints) = PathPoint([0, 0]);
            
            for i = 1:numPoints
                t = (i - 1) / (numPoints - 1);
                position = (1 - t) * startPos + t * goalPos;
                
                fallbackPath(i) = PathPoint(position, ...
                    'velocity', [0, 0], ...
                    'timestamp', t * 2.0, ...
                    'nodeType', obj.getNodeType(i, numPoints));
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
            info.totalTime = sum(obj.timeDiffs);
            info.numPoses = obj.numPoses;
            info.algorithm = obj.AlgorithmName;
            info.message = 'TEB planning successful';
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
            info.totalTime = 0;
            info.numPoses = 0;
            info.algorithm = obj.AlgorithmName;
            info.message = message;
        end
    end
end