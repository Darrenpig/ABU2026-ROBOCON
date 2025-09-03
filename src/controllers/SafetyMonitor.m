classdef SafetyMonitor < handle
    % SafetyMonitor - 多机器人安全监控器
    % 负责监控机器人间的安全距离、碰撞检测和紧急停止等功能
    % 支持ABU2026比赛中单遥控+单自动协同模式的安全需求
    
    properties (Access = private)
        % 安全配置参数
        safetyConfig = struct(...
            'minSafeDistance', 0.6, ...        % 最小安全距离 (m)
            'warningDistance', 0.8, ...        % 警告距离 (m)
            'emergencyDistance', 0.4, ...      % 紧急停止距离 (m)
            'collisionRadius', 0.3, ...        % 碰撞检测半径 (m)
            'maxVelocityNearRobot', 0.5, ...   % 接近其他机器人时的最大速度 (m/s)
            'safetyMargin', 0.05, ...          % 安全余量 (m)
            'checkFrequency', 20 ...           % 安全检查频率 (Hz)
        );
        
        % 机器人信息
        robotStates = containers.Map();     % 机器人状态信息
        robotSizes = containers.Map();      % 机器人尺寸信息
        robotCapabilities = containers.Map(); % 机器人能力信息
        
        % 安全状态监控
        safetyStatus = struct(...
            'overallSafety', true, ...         % 整体安全状态
            'activeWarnings', {{}}, ...        % 活跃警告列表
            'emergencyStops', {{}}, ...        % 紧急停止列表
            'collisionRisks', {{}}, ...        % 碰撞风险列表
            'lastUpdateTime', 0 ...            % 最后更新时间
        );
        
        % 碰撞检测与预测
        collisionDetector = struct(...
            'enabled', true, ...               % 碰撞检测使能
            'predictionHorizon', 2.0, ...      % 预测时间窗口 (s)
            'timeStep', 0.1, ...               % 预测时间步长 (s)
            'riskThreshold', 0.7, ...          % 风险阈值
            'velocityBuffer', 0.1 ...          % 速度缓冲 (m/s)
        );
        
        % 紧急停止管理
        emergencyManager = struct(...
            'enabled', true, ...               % 紧急停止使能
            'stopTimeout', 5.0, ...            % 停止超时时间 (s)
            'recoveryTime', 2.0, ...           % 恢复时间 (s)
            'maxStopsPerMinute', 10, ...       % 每分钟最大停止次数
            'stopHistory', [] ...              % 停止历史记录
        );
        
        % 安全区域管理
        safetyZones = struct(...
            'restrictedAreas', {{}}, ...       % 限制区域列表
            'safeAreas', {{}}, ...             % 安全区域列表
            'dynamicZones', {{}}, ...          % 动态安全区域
            'zoneViolations', {{}} ...         % 区域违规记录
        );
        
        % 通信与协调
        communicationInterface = [];
        coordinationStrategy = [];
        
        % 性能监控
        performanceMetrics = struct(...
            'safetyCheckCount', 0, ...         % 安全检查次数
            'warningCount', 0, ...             % 警告次数
            'emergencyStopCount', 0, ...       % 紧急停止次数
            'collisionAvoidanceCount', 0, ...  % 避碰次数
            'averageResponseTime', 0, ...      % 平均响应时间 (ms)
            'maxResponseTime', 0, ...          % 最大响应时间 (ms)
            'systemUptime', 0 ...              % 系统运行时间 (s)
        );
        
        % 事件处理
        eventHandlers = containers.Map();
        eventQueue = {};
        
        % 日志记录
        logger = [];
        logLevel = 'INFO';
    end
    
    methods (Access = public)
        function obj = SafetyMonitor(config)
            % 构造函数
            if nargin > 0 && isstruct(config)
                obj.updateConfiguration(config);
            end
            
            obj.initializeEventHandlers();
            obj.initializeSafetyZones();
            
            % 记录初始化日志
            obj.logMessage('INFO', 'SafetyMonitor initialized successfully');
        end
        
        function success = startMonitoring(obj)
            % 启动安全监控
            try
                obj.safetyStatus.overallSafety = true;
                obj.safetyStatus.lastUpdateTime = now;
                
                % 启动定时器进行周期性安全检查
                obj.schedulePeriodicSafetyCheck();
                
                obj.logMessage('INFO', 'Safety monitoring started');
                success = true;
            catch ME
                obj.logMessage('ERROR', ['Failed to start monitoring: ' ME.message]);
                success = false;
            end
        end
        
        function success = stopMonitoring(obj)
            % 停止安全监控
            try
                % 停止所有定时器
                obj.stopPeriodicSafetyCheck();
                
                % 清除紧急停止状态
                obj.clearAllEmergencyStops();
                
                obj.logMessage('INFO', 'Safety monitoring stopped');
                success = true;
            catch ME
                obj.logMessage('ERROR', ['Failed to stop monitoring: ' ME.message]);
                success = false;
            end
        end
        
        function registerRobot(obj, robotId, robotState, robotSize)
            % 注册机器人
            obj.robotStates(robotId) = robotState;
            obj.robotSizes(robotId) = robotSize;
            
            % 初始化机器人能力信息
            capabilities = struct(...
                'maxVelocity', 2.0, ...
                'maxAcceleration', 1.0, ...
                'emergencyStopCapable', true, ...
                'collisionAvoidanceEnabled', true
            );
            obj.robotCapabilities(robotId) = capabilities;
            
            obj.logMessage('INFO', ['Robot ' robotId ' registered for safety monitoring']);
        end
        
        function unregisterRobot(obj, robotId)
            % 注销机器人
            if obj.robotStates.isKey(robotId)
                obj.robotStates.remove(robotId);
                obj.robotSizes.remove(robotId);
                obj.robotCapabilities.remove(robotId);
                
                obj.logMessage('INFO', ['Robot ' robotId ' unregistered from safety monitoring']);
            end
        end
        
        function safetyResult = checkSafety(obj, robotStates)
            % 执行安全检查
            startTime = tic;
            
            % 更新机器人状态
            obj.updateRobotStates(robotStates);
            
            % 执行各项安全检查
            distanceCheck = obj.checkSafeDistances();
            collisionCheck = obj.checkCollisionRisk();
            zoneCheck = obj.checkSafetyZones();
            velocityCheck = obj.checkVelocityLimits();
            
            % 综合安全评估
            safetyResult = struct(...
                'isSafe', distanceCheck.isSafe && collisionCheck.isSafe && zoneCheck.isSafe && velocityCheck.isSafe, ...
                'warnings', [distanceCheck.warnings, collisionCheck.warnings, zoneCheck.warnings, velocityCheck.warnings], ...
                'emergencyActions', [distanceCheck.emergencyActions, collisionCheck.emergencyActions], ...
                'recommendations', [distanceCheck.recommendations, collisionCheck.recommendations, velocityCheck.recommendations], ...
                'responseTime', toc(startTime) * 1000 ... % ms
            );
            
            % 更新性能指标
            obj.updatePerformanceMetrics(safetyResult);
            
            % 处理安全事件
            obj.processSafetyEvents(safetyResult);
            
            % 更新安全状态
            obj.safetyStatus.overallSafety = safetyResult.isSafe;
            obj.safetyStatus.lastUpdateTime = now;
        end
        
        function success = executeEmergencyStop(obj, robotId, reason)
            % 执行紧急停止
            try
                if ~obj.robotStates.isKey(robotId)
                    obj.logMessage('WARNING', ['Cannot execute emergency stop: Robot ' robotId ' not registered']);
                    success = false;
                    return;
                end
                
                % 记录紧急停止
                stopRecord = struct(...
                    'robotId', robotId, ...
                    'reason', reason, ...
                    'timestamp', now, ...
                    'resolved', false
                );
                
                obj.safetyStatus.emergencyStops{end+1} = stopRecord;
                obj.emergencyManager.stopHistory(end+1) = stopRecord;
                
                % 发送紧急停止指令
                if ~isempty(obj.communicationInterface)
                    obj.communicationInterface.sendEmergencyStop(robotId, reason);
                end
                
                % 更新性能指标
                obj.performanceMetrics.emergencyStopCount = obj.performanceMetrics.emergencyStopCount + 1;
                
                obj.logMessage('CRITICAL', ['Emergency stop executed for robot ' robotId ': ' reason]);
                success = true;
            catch ME
                obj.logMessage('ERROR', ['Failed to execute emergency stop: ' ME.message]);
                success = false;
            end
        end
        
        function success = resolveEmergencyStop(obj, robotId)
            % 解除紧急停止
            try
                % 查找并解除紧急停止
                for i = 1:length(obj.safetyStatus.emergencyStops)
                    stop = obj.safetyStatus.emergencyStops{i};
                    if strcmp(stop.robotId, robotId) && ~stop.resolved
                        obj.safetyStatus.emergencyStops{i}.resolved = true;
                        obj.safetyStatus.emergencyStops{i}.resolveTime = now;
                        break;
                    end
                end
                
                % 发送恢复指令
                if ~isempty(obj.communicationInterface)
                    obj.communicationInterface.sendResumeCommand(robotId);
                end
                
                obj.logMessage('INFO', ['Emergency stop resolved for robot ' robotId]);
                success = true;
            catch ME
                obj.logMessage('ERROR', ['Failed to resolve emergency stop: ' ME.message]);
                success = false;
            end
        end
        
        function addSafetyZone(obj, zoneName, zoneType, boundaries, restrictions)
            % 添加安全区域
            zone = struct(...
                'name', zoneName, ...
                'type', zoneType, ...  % 'restricted', 'safe', 'dynamic'
                'boundaries', boundaries, ...
                'restrictions', restrictions, ...
                'active', true, ...
                'createdTime', now
            );
            
            switch zoneType
                case 'restricted'
                    obj.safetyZones.restrictedAreas{end+1} = zone;
                case 'safe'
                    obj.safetyZones.safeAreas{end+1} = zone;
                case 'dynamic'
                    obj.safetyZones.dynamicZones{end+1} = zone;
            end
            
            obj.logMessage('INFO', ['Safety zone added: ' zoneName ' (' zoneType ')']);
        end
        
        function removeSafetyZone(obj, zoneName)
            % 移除安全区域
            obj.removeZoneFromList(obj.safetyZones.restrictedAreas, zoneName);
            obj.removeZoneFromList(obj.safetyZones.safeAreas, zoneName);
            obj.removeZoneFromList(obj.safetyZones.dynamicZones, zoneName);
            
            obj.logMessage('INFO', ['Safety zone removed: ' zoneName]);
        end
        
        function status = getSafetyStatus(obj)
            % 获取安全状态
            status = obj.safetyStatus;
            status.performanceMetrics = obj.performanceMetrics;
        end
        
        function metrics = getPerformanceMetrics(obj)
            % 获取性能指标
            metrics = obj.performanceMetrics;
            metrics.systemUptime = (now - obj.performanceMetrics.systemUptime) * 24 * 3600; % 转换为秒
        end
        
        function updateConfiguration(obj, newConfig)
            % 更新配置参数
            if isstruct(newConfig)
                fields = fieldnames(newConfig);
                for i = 1:length(fields)
                    if isfield(obj.safetyConfig, fields{i})
                        obj.safetyConfig.(fields{i}) = newConfig.(fields{i});
                    end
                end
                
                obj.logMessage('INFO', 'Safety configuration updated');
            end
        end
        
        function reset(obj)
            % 重置安全监控器
            obj.safetyStatus.overallSafety = true;
            obj.safetyStatus.activeWarnings = {};
            obj.safetyStatus.emergencyStops = {};
            obj.safetyStatus.collisionRisks = {};
            
            obj.performanceMetrics.safetyCheckCount = 0;
            obj.performanceMetrics.warningCount = 0;
            obj.performanceMetrics.emergencyStopCount = 0;
            obj.performanceMetrics.collisionAvoidanceCount = 0;
            
            obj.logMessage('INFO', 'SafetyMonitor reset completed');
        end
    end
    
    methods (Access = private)
        function initializeEventHandlers(obj)
            % 初始化事件处理器
            obj.eventHandlers('collision_warning') = @obj.handleCollisionWarning;
            obj.eventHandlers('distance_violation') = @obj.handleDistanceViolation;
            obj.eventHandlers('zone_violation') = @obj.handleZoneViolation;
            obj.eventHandlers('velocity_violation') = @obj.handleVelocityViolation;
        end
        
        function initializeSafetyZones(obj)
            % 初始化默认安全区域
            % 可以根据比赛场地添加默认的安全区域
        end
        
        function updateRobotStates(obj, robotStates)
            % 更新机器人状态
            robotIds = keys(robotStates);
            for i = 1:length(robotIds)
                robotId = robotIds{i};
                if obj.robotStates.isKey(robotId)
                    obj.robotStates(robotId) = robotStates(robotId);
                end
            end
        end
        
        function result = checkSafeDistances(obj)
            % 检查安全距离
            result = struct('isSafe', true, 'warnings', {{}}, 'emergencyActions', {{}}, 'recommendations', {{}});
            
            robotIds = keys(obj.robotStates);
            for i = 1:length(robotIds)
                for j = i+1:length(robotIds)
                    robot1Id = robotIds{i};
                    robot2Id = robotIds{j};
                    
                    state1 = obj.robotStates(robot1Id);
                    state2 = obj.robotStates(robot2Id);
                    
                    distance = norm(state1.position(1:2) - state2.position(1:2));
                    
                    if distance < obj.safetyConfig.emergencyDistance
                        result.isSafe = false;
                        result.emergencyActions{end+1} = struct(...
                            'type', 'emergency_stop', ...
                            'robots', {{robot1Id, robot2Id}}, ...
                            'reason', 'Critical distance violation'
                        );
                    elseif distance < obj.safetyConfig.warningDistance
                        result.warnings{end+1} = struct(...
                            'type', 'distance_warning', ...
                            'robots', {{robot1Id, robot2Id}}, ...
                            'distance', distance, ...
                            'threshold', obj.safetyConfig.warningDistance
                        );
                    end
                end
            end
        end
        
        function result = checkCollisionRisk(obj)
            % 检查碰撞风险
            result = struct('isSafe', true, 'warnings', {{}}, 'emergencyActions', {{}});
            
            if ~obj.collisionDetector.enabled
                return;
            end
            
            robotIds = keys(obj.robotStates);
            for i = 1:length(robotIds)
                for j = i+1:length(robotIds)
                    robot1Id = robotIds{i};
                    robot2Id = robotIds{j};
                    
                    risk = obj.predictCollisionRisk(robot1Id, robot2Id);
                    
                    if risk > obj.collisionDetector.riskThreshold
                        result.isSafe = false;
                        result.emergencyActions{end+1} = struct(...
                            'type', 'collision_avoidance', ...
                            'robots', {{robot1Id, robot2Id}}, ...
                            'risk', risk
                        );
                    elseif risk > 0.3
                        result.warnings{end+1} = struct(...
                            'type', 'collision_warning', ...
                            'robots', {{robot1Id, robot2Id}}, ...
                            'risk', risk
                        );
                    end
                end
            end
        end
        
        function result = checkSafetyZones(obj)
            % 检查安全区域
            result = struct('isSafe', true, 'warnings', {{}});
            
            robotIds = keys(obj.robotStates);
            for i = 1:length(robotIds)
                robotId = robotIds{i};
                state = obj.robotStates(robotId);
                
                % 检查限制区域
                for j = 1:length(obj.safetyZones.restrictedAreas)
                    zone = obj.safetyZones.restrictedAreas{j};
                    if zone.active && obj.isPointInZone(state.position(1:2), zone.boundaries)
                        result.isSafe = false;
                        result.warnings{end+1} = struct(...
                            'type', 'zone_violation', ...
                            'robot', robotId, ...
                            'zone', zone.name
                        );
                    end
                end
            end
        end
        
        function result = checkVelocityLimits(obj)
            % 检查速度限制
            result = struct('isSafe', true, 'warnings', {{}}, 'recommendations', {{}});
            
            robotIds = keys(obj.robotStates);
            for i = 1:length(robotIds)
                robotId = robotIds{i};
                state = obj.robotStates(robotId);
                
                % 检查是否接近其他机器人
                nearbyRobots = obj.findNearbyRobots(robotId, obj.safetyConfig.warningDistance);
                
                if ~isempty(nearbyRobots)
                    currentSpeed = norm(state.velocity(1:2));
                    if currentSpeed > obj.safetyConfig.maxVelocityNearRobot
                        result.warnings{end+1} = struct(...
                            'type', 'velocity_warning', ...
                            'robot', robotId, ...
                            'currentSpeed', currentSpeed, ...
                            'maxAllowed', obj.safetyConfig.maxVelocityNearRobot
                        );
                        
                        result.recommendations{end+1} = struct(...
                            'type', 'reduce_velocity', ...
                            'robot', robotId, ...
                            'recommendedSpeed', obj.safetyConfig.maxVelocityNearRobot
                        );
                    end
                end
            end
        end
        
        function risk = predictCollisionRisk(obj, robot1Id, robot2Id)
            % 预测碰撞风险
            state1 = obj.robotStates(robot1Id);
            state2 = obj.robotStates(robot2Id);
            
            % 简化的碰撞风险预测算法
            pos1 = state1.position(1:2);
            pos2 = state2.position(1:2);
            vel1 = state1.velocity(1:2);
            vel2 = state2.velocity(1:2);
            
            % 计算相对位置和速度
            relPos = pos2 - pos1;
            relVel = vel2 - vel1;
            
            % 计算最近接近时间
            if norm(relVel) < 1e-6
                risk = 0;
                return;
            end
            
            tClosest = -dot(relPos, relVel) / dot(relVel, relVel);
            
            if tClosest < 0 || tClosest > obj.collisionDetector.predictionHorizon
                risk = 0;
                return;
            end
            
            % 计算最近距离
            closestDist = norm(relPos + tClosest * relVel);
            
            % 计算风险值
            if closestDist < obj.safetyConfig.collisionRadius
                risk = 1 - (closestDist / obj.safetyConfig.collisionRadius);
            else
                risk = 0;
            end
        end
        
        function nearbyRobots = findNearbyRobots(obj, robotId, distance)
            % 查找附近的机器人
            nearbyRobots = {};
            
            if ~obj.robotStates.isKey(robotId)
                return;
            end
            
            targetState = obj.robotStates(robotId);
            robotIds = keys(obj.robotStates);
            
            for i = 1:length(robotIds)
                otherId = robotIds{i};
                if strcmp(otherId, robotId)
                    continue;
                end
                
                otherState = obj.robotStates(otherId);
                dist = norm(targetState.position(1:2) - otherState.position(1:2));
                
                if dist <= distance
                    nearbyRobots{end+1} = otherId;
                end
            end
        end
        
        function inZone = isPointInZone(obj, point, boundaries)
            % 检查点是否在区域内
            % 简化实现，假设boundaries是矩形 [xmin, ymin, xmax, ymax]
            if length(boundaries) >= 4
                inZone = point(1) >= boundaries(1) && point(1) <= boundaries(3) && ...
                         point(2) >= boundaries(2) && point(2) <= boundaries(4);
            else
                inZone = false;
            end
        end
        
        function updatePerformanceMetrics(obj, safetyResult)
            % 更新性能指标
            obj.performanceMetrics.safetyCheckCount = obj.performanceMetrics.safetyCheckCount + 1;
            obj.performanceMetrics.warningCount = obj.performanceMetrics.warningCount + length(safetyResult.warnings);
            
            % 更新响应时间
            if safetyResult.responseTime > obj.performanceMetrics.maxResponseTime
                obj.performanceMetrics.maxResponseTime = safetyResult.responseTime;
            end
            
            % 计算平均响应时间
            alpha = 0.1; % 平滑因子
            obj.performanceMetrics.averageResponseTime = ...
                alpha * safetyResult.responseTime + (1 - alpha) * obj.performanceMetrics.averageResponseTime;
        end
        
        function processSafetyEvents(obj, safetyResult)
            % 处理安全事件
            % 处理警告
            for i = 1:length(safetyResult.warnings)
                warning = safetyResult.warnings{i};
                obj.processEvent(warning.type, warning);
            end
            
            % 处理紧急行动
            for i = 1:length(safetyResult.emergencyActions)
                action = safetyResult.emergencyActions{i};
                obj.processEmergencyAction(action);
            end
        end
        
        function processEvent(obj, eventType, eventData)
            % 处理事件
            if obj.eventHandlers.isKey(eventType)
                handler = obj.eventHandlers(eventType);
                handler(eventData);
            end
        end
        
        function processEmergencyAction(obj, action)
            % 处理紧急行动
            switch action.type
                case 'emergency_stop'
                    for i = 1:length(action.robots)
                        obj.executeEmergencyStop(action.robots{i}, action.reason);
                    end
                case 'collision_avoidance'
                    obj.performanceMetrics.collisionAvoidanceCount = ...
                        obj.performanceMetrics.collisionAvoidanceCount + 1;
                    % 可以添加更多避碰逻辑
            end
        end
        
        function handleCollisionWarning(obj, eventData)
            % 处理碰撞警告
            obj.logMessage('WARNING', ['Collision warning: Risk=' num2str(eventData.risk)]);
        end
        
        function handleDistanceViolation(obj, eventData)
            % 处理距离违规
            obj.logMessage('WARNING', ['Distance violation: ' num2str(eventData.distance) 'm']);
        end
        
        function handleZoneViolation(obj, eventData)
            % 处理区域违规
            obj.logMessage('WARNING', ['Zone violation: Robot ' eventData.robot ' in ' eventData.zone]);
        end
        
        function handleVelocityViolation(obj, eventData)
            % 处理速度违规
            obj.logMessage('WARNING', ['Velocity violation: Robot ' eventData.robot]);
        end
        
        function schedulePeriodicSafetyCheck(obj)
            % 安排周期性安全检查
            % 这里可以使用MATLAB的timer对象实现周期性检查
        end
        
        function stopPeriodicSafetyCheck(obj)
            % 停止周期性安全检查
        end
        
        function clearAllEmergencyStops(obj)
            % 清除所有紧急停止
            obj.safetyStatus.emergencyStops = {};
        end
        
        function removeZoneFromList(obj, zoneList, zoneName)
            % 从区域列表中移除指定区域
            for i = length(zoneList):-1:1
                if strcmp(zoneList{i}.name, zoneName)
                    zoneList(i) = [];
                    break;
                end
            end
        end
        
        function logMessage(obj, level, message)
            % 记录日志消息
            timestamp = datestr(now, 'yyyy-mm-dd HH:MM:SS.FFF');
            logEntry = ['[' timestamp '] [' level '] SafetyMonitor: ' message];
            
            % 输出到命令窗口
            if strcmp(level, 'ERROR') || strcmp(level, 'CRITICAL')
                fprintf(2, '%s\n', logEntry);
            else
                fprintf('%s\n', logEntry);
            end
            
            % 可以添加文件日志记录
        end
    end
end