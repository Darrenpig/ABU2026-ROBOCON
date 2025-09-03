classdef MultiRobotCoordinator < MultiRobotInterface
    % MultiRobotCoordinator - ABU2026多机器人协调控制器
    % 支持单遥控+单自动协同模式，实现任务分配、状态监控和协调控制
    
    properties (Access = private)
        robots              % 机器人状态字典 (containers.Map)
        taskQueue           % 任务队列 (cell array)
        coordinationMode    % 协调模式 ('manual_auto', 'dual_auto', 'dual_manual')
        safetyDistance      % 安全距离 (m)
        communicationRange  % 通信范围 (m)
        updateRate          % 更新频率 (Hz)
        
        % 状态监控
        lastUpdateTime      % 上次更新时间
        collisionRisks      % 碰撞风险评估
        emergencyStop       % 紧急停止标志
        
        % 任务管理
        currentTasks        % 当前任务分配 (containers.Map)
        taskHistory         % 任务历史记录
        
        % 通信管理
        communicationStatus % 通信状态
        messageQueue        % 消息队列
        
        % 性能统计
        statistics          % 协调性能统计
    end
    
    methods
        function obj = MultiRobotCoordinator()
            % 构造函数
            obj.robots = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.taskQueue = {};
            obj.coordinationMode = 'manual_auto'; % 默认单遥控+单自动模式
            obj.safetyDistance = 0.5; % 50cm安全距离
            obj.communicationRange = 10.0; % 10m通信范围
            obj.updateRate = 10; % 10Hz更新频率
            
            obj.lastUpdateTime = 0;
            obj.collisionRisks = containers.Map();
            obj.emergencyStop = false;
            
            obj.currentTasks = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.taskHistory = {};
            
            obj.communicationStatus = containers.Map();
            obj.messageQueue = {};
            
            obj.statistics = struct('totalTasks', 0, 'completedTasks', 0, ...
                                  'collisionAvoidances', 0, 'communicationErrors', 0);
        end
        
        %% MultiRobotInterface 抽象方法实现
        function success = assignTask(obj, robotId, task)
            % 分配任务给指定机器人
            try
                if ~obj.robots.isKey(robotId)
                    warning('Robot %s not registered', robotId);
                    success = false;
                    return;
                end
                
                % 检查机器人状态
                robotState = obj.robots(robotId);
                if ~strcmp(robotState.status, 'ready') && ~strcmp(robotState.status, 'idle')
                    warning('Robot %s is not available for new tasks', robotId);
                    success = false;
                    return;
                end
                
                % 验证任务与协调模式兼容性
                if ~obj.validateTaskCompatibility(robotId, task)
                    success = false;
                    return;
                end
                
                % 分配任务
                task.assignedRobot = robotId;
                task.assignTime = datetime('now');
                task.status = 'assigned';
                
                obj.currentTasks(robotId) = task;
                obj.taskHistory{end+1} = task;
                obj.statistics.totalTasks = obj.statistics.totalTasks + 1;
                
                % 更新机器人状态
                robotState.status = 'busy';
                robotState.currentTask = task;
                obj.robots(robotId) = robotState;
                
                success = true;
                
            catch ME
                warning('Failed to assign task: %s', ME.message);
                success = false;
            end
        end
        
        function status = getRobotStatus(obj, robotId)
            % 获取机器人状态
            if obj.robots.isKey(robotId)
                status = obj.robots(robotId);
            else
                status = [];
                warning('Robot %s not found', robotId);
            end
        end
        
        function success = coordinateMotion(obj, robotIds)
            % 协调多机器人运动
            try
                if obj.emergencyStop
                    success = false;
                    return;
                end
                
                % 获取所有机器人当前状态
                robotStates = {};
                for i = 1:length(robotIds)
                    if obj.robots.isKey(robotIds{i})
                        robotStates{end+1} = obj.robots(robotIds{i});
                    end
                end
                
                if length(robotStates) < 2
                    success = true;
                    return;
                end
                
                % 碰撞检测和避免
                collisionRisk = obj.detectCollisionRisk(robotStates);
                if collisionRisk
                    success = obj.resolveCollisionRisk(robotStates);
                    obj.statistics.collisionAvoidances = obj.statistics.collisionAvoidances + 1;
                else
                    success = true;
                end
                
                % 更新协调状态
                obj.updateCoordinationStatus(robotStates);
                
            catch ME
                warning('Motion coordination failed: %s', ME.message);
                success = false;
            end
        end
        
        %% MultiRobotInterface 具体方法实现
        function success = registerRobot(obj, robotId, robotState)
            % 注册机器人
            try
                if obj.robots.isKey(robotId)
                    warning('Robot %s already registered', robotId);
                end
                
                % 设置初始状态
                robotState.registrationTime = datetime('now');
                robotState.lastUpdateTime = datetime('now');
                if ~isfield(robotState, 'status')
                    robotState.status = 'idle';
                end
                
                obj.robots(robotId) = robotState;
                obj.communicationStatus(robotId) = struct('connected', true, ...
                                                        'lastContact', datetime('now'), ...
                                                        'messageCount', 0);
                
                success = true;
                
            catch ME
                warning('Failed to register robot: %s', ME.message);
                success = false;
            end
        end
        
        function success = unregisterRobot(obj, robotId)
            % 注销机器人
            try
                if ~obj.robots.isKey(robotId)
                    warning('Robot %s not registered', robotId);
                    success = false;
                    return;
                end
                
                % 清理相关数据
                obj.robots.remove(robotId);
                if obj.currentTasks.isKey(robotId)
                    obj.currentTasks.remove(robotId);
                end
                if obj.communicationStatus.isKey(robotId)
                    obj.communicationStatus.remove(robotId);
                end
                if obj.collisionRisks.isKey(robotId)
                    obj.collisionRisks.remove(robotId);
                end
                
                success = true;
                
            catch ME
                warning('Failed to unregister robot: %s', ME.message);
                success = false;
            end
        end
        
        function setCoordinationMode(obj, mode)
            % 设置协调模式
            validModes = {'manual_auto', 'dual_auto', 'dual_manual'};
            if ismember(mode, validModes)
                obj.coordinationMode = mode;
            else
                error('Invalid coordination mode: %s', mode);
            end
        end
        
        function mode = getCoordinationMode(obj)
            % 获取当前协调模式
            mode = obj.coordinationMode;
        end
        
        function success = updateRobotStatus(obj, robotId, status)
            % 更新机器人状态
            try
                if ~obj.robots.isKey(robotId)
                    warning('Robot %s not registered', robotId);
                    success = false;
                    return;
                end
                
                robotState = obj.robots(robotId);
                
                % 更新状态字段
                fields = fieldnames(status);
                for i = 1:length(fields)
                    robotState.(fields{i}) = status.(fields{i});
                end
                
                robotState.lastUpdateTime = datetime('now');
                obj.robots(robotId) = robotState;
                
                % 更新通信状态
                if obj.communicationStatus.isKey(robotId)
                    commStatus = obj.communicationStatus(robotId);
                    commStatus.lastContact = datetime('now');
                    commStatus.messageCount = commStatus.messageCount + 1;
                    obj.communicationStatus(robotId) = commStatus;
                end
                
                success = true;
                
            catch ME
                warning('Failed to update robot status: %s', ME.message);
                success = false;
            end
        end
        
        function risks = checkCollisionRisk(obj)
            % 检查碰撞风险
            risks = {};
            robotIds = keys(obj.robots);
            
            for i = 1:length(robotIds)
                for j = i+1:length(robotIds)
                    robot1 = obj.robots(robotIds{i});
                    robot2 = obj.robots(robotIds{j});
                    
                    % 计算距离
                    distance = norm([robot1.position.x - robot2.position.x, ...
                                   robot1.position.y - robot2.position.y]);
                    
                    % 考虑机器人尺寸和安全距离
                    minDistance = (robot1.dimensions.length + robot2.dimensions.length) / 2 + obj.safetyDistance;
                    
                    if distance < minDistance
                        risk = struct('robot1', robotIds{i}, 'robot2', robotIds{j}, ...
                                    'distance', distance, 'minDistance', minDistance, ...
                                    'riskLevel', (minDistance - distance) / minDistance);
                        risks{end+1} = risk;
                    end
                end
            end
            
            obj.collisionRisks = containers.Map();
            for i = 1:length(risks)
                key = sprintf('%s_%s', risks{i}.robot1, risks{i}.robot2);
                obj.collisionRisks(key) = risks{i};
            end
        end
        
        function success = emergencyStopAll(obj)
            % 紧急停止所有机器人
            try
                obj.emergencyStop = true;
                robotIds = keys(obj.robots);
                
                for i = 1:length(robotIds)
                    robotState = obj.robots(robotIds{i});
                    robotState.status = 'emergency_stop';
                    robotState.velocity = struct('linear', [0, 0], 'angular', 0);
                    obj.robots(robotIds{i}) = robotState;
                end
                
                success = true;
                
            catch ME
                warning('Emergency stop failed: %s', ME.message);
                success = false;
            end
        end
        
        function success = resumeOperation(obj)
            % 恢复正常操作
            try
                obj.emergencyStop = false;
                robotIds = keys(obj.robots);
                
                for i = 1:length(robotIds)
                    robotState = obj.robots(robotIds{i});
                    if strcmp(robotState.status, 'emergency_stop')
                        robotState.status = 'idle';
                        obj.robots(robotIds{i}) = robotState;
                    end
                end
                
                success = true;
                
            catch ME
                warning('Resume operation failed: %s', ME.message);
                success = false;
            end
        end
        
        %% 辅助方法
        function valid = validateTaskCompatibility(obj, robotId, task)
            % 验证任务与协调模式的兼容性
            valid = true;
            
            switch obj.coordinationMode
                case 'manual_auto'
                    % 单遥控+单自动模式
                    robotState = obj.robots(robotId);
                    if strcmp(task.type, 'manual') && strcmp(robotState.controlMode, 'automatic')
                        warning('Manual task assigned to automatic robot in manual_auto mode');
                        valid = false;
                    elseif strcmp(task.type, 'automatic') && strcmp(robotState.controlMode, 'manual')
                        warning('Automatic task assigned to manual robot in manual_auto mode');
                        valid = false;
                    end
                    
                case 'dual_auto'
                    % 双自动模式
                    if ~strcmp(task.type, 'automatic')
                        warning('Only automatic tasks allowed in dual_auto mode');
                        valid = false;
                    end
                    
                case 'dual_manual'
                    % 双遥控模式
                    if ~strcmp(task.type, 'manual')
                        warning('Only manual tasks allowed in dual_manual mode');
                        valid = false;
                    end
            end
        end
        
        function collisionRisk = detectCollisionRisk(obj, robotStates)
            % 检测碰撞风险
            collisionRisk = false;
            
            for i = 1:length(robotStates)
                for j = i+1:length(robotStates)
                    % 计算预测位置
                    pos1 = obj.predictPosition(robotStates{i}, 1.0); % 1秒预测
                    pos2 = obj.predictPosition(robotStates{j}, 1.0);
                    
                    distance = norm([pos1.x - pos2.x, pos1.y - pos2.y]);
                    minDistance = (robotStates{i}.dimensions.length + robotStates{j}.dimensions.length) / 2 + obj.safetyDistance;
                    
                    if distance < minDistance
                        collisionRisk = true;
                        return;
                    end
                end
            end
        end
        
        function success = resolveCollisionRisk(obj, robotStates)
            % 解决碰撞风险
            success = true;
            
            % 简单的优先级策略：手动控制优先于自动控制
            for i = 1:length(robotStates)
                if strcmp(robotStates{i}.controlMode, 'automatic')
                    % 自动机器人减速或停止
                    robotStates{i}.velocity.linear = robotStates{i}.velocity.linear * 0.5;
                    if norm(robotStates{i}.velocity.linear) < 0.1
                        robotStates{i}.velocity.linear = [0, 0];
                        robotStates{i}.status = 'waiting';
                    end
                    obj.robots(robotStates{i}.id) = robotStates{i};
                end
            end
        end
        
        function predictedPos = predictPosition(obj, robotState, timeHorizon)
            % 预测机器人位置
            predictedPos = robotState.position;
            predictedPos.x = predictedPos.x + robotState.velocity.linear(1) * timeHorizon;
            predictedPos.y = predictedPos.y + robotState.velocity.linear(2) * timeHorizon;
            predictedPos.theta = predictedPos.theta + robotState.velocity.angular * timeHorizon;
        end
        
        function updateCoordinationStatus(obj, robotStates)
            % 更新协调状态
            obj.lastUpdateTime = datetime('now');
            
            % 更新统计信息
            for i = 1:length(robotStates)
                if strcmp(robotStates{i}.status, 'completed')
                    obj.statistics.completedTasks = obj.statistics.completedTasks + 1;
                end
            end
        end
        
        function stats = getStatistics(obj)
            % 获取协调统计信息
            stats = obj.statistics;
            stats.successRate = stats.completedTasks / max(stats.totalTasks, 1);
            stats.activeRobots = obj.robots.Count;
            stats.activeTasks = obj.currentTasks.Count;
        end
        
        function updateCoordination(obj, deltaTime)
            % 更新协调控制
            % deltaTime: 时间步长
            
            if obj.emergencyStop
                return;
            end
            
            % 更新机器人状态
            robotIds = keys(obj.robots);
            if isempty(robotIds)
                return;
            end
            
            % 检查碰撞风险
            obj.checkCollisionRisk();
            
            % 协调运动
            obj.coordinateMotion(robotIds);
            
            % 更新通信状态
            obj.updateCommunicationStatus();
            
            % 更新统计信息
            obj.updateCoordinationStatus({});
        end
        

        
        function updateCommunicationStatus(obj)
            % 更新通信状态
            robotIds = keys(obj.robots);
            for i = 1:length(robotIds)
                robotId = robotIds{i};
                % 模拟通信状态检查
                if rand() > 0.95  % 5%的通信失败率
                    obj.communicationStatus(robotId) = false;
                    obj.statistics.communicationErrors = obj.statistics.communicationErrors + 1;
                else
                    obj.communicationStatus(robotId) = true;
                end
            end
        end
        
        function centralizedCoordination(obj, robotIds)
            % 集中式协调
            % 简化实现：按优先级分配任务
            for i = 1:length(robotIds)
                robotId = robotIds{i};
                if obj.communicationStatus.isKey(robotId) && obj.communicationStatus(robotId)
                    % 机器人通信正常，可以接收协调指令
                    continue;
                end
            end
        end
        
        function distributedCoordination(obj, robotIds)
            % 分布式协调
            % 简化实现：机器人自主协调
            for i = 1:length(robotIds)
                robotId = robotIds{i};
                if obj.communicationStatus.isKey(robotId) && obj.communicationStatus(robotId)
                    % 机器人间直接通信协调
                    continue;
                end
            end
        end
        
        function hybridCoordination(obj, robotIds)
            % 混合式协调
            % 结合集中式和分布式的优点
            obj.centralizedCoordination(robotIds);
            obj.distributedCoordination(robotIds);
        end
        
        function resolveConflicts(obj)
            % 解决冲突
            if obj.emergencyStop
                return;
            end
            
            % 检查并解决碰撞风险
            risks = obj.checkCollisionRisk();
            if ~isempty(risks)
                robotIds = keys(obj.robots);
                robotStates = {};
                for i = 1:length(robotIds)
                    robotStates{end+1} = obj.robots(robotIds{i});
                end
                obj.resolveCollisionRisk(robotStates);
            end
        end
        
        function reset(obj)
            % 重置协调器
            obj.robots = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.taskQueue = {};
            obj.currentTasks = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.collisionRisks = containers.Map();
            obj.communicationStatus = containers.Map();
            obj.emergencyStop = false;
            obj.statistics = struct('totalTasks', 0, 'completedTasks', 0, ...
                                  'collisionAvoidances', 0, 'communicationErrors', 0);
        end
    end
end