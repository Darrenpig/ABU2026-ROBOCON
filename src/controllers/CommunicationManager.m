classdef CommunicationManager < handle
    % CommunicationManager - 多机器人通信管理器
    % 负责处理机器人间的通信协调，包括消息传递、状态同步、指令分发等功能
    % 支持ABU2026比赛中单遥控+单自动协同模式的通信需求
    
    properties (Access = private)
        % 通信配置
        communicationProtocol   % 通信协议类型 ('tcp', 'udp', 'serial', 'wireless')
        networkConfig          % 网络配置参数
        messageQueue           % 消息队列
        connectionPool         % 连接池
        
        % 机器人通信状态
        robotConnections       % 机器人连接状态 containers.Map
        lastHeartbeat         % 最后心跳时间 containers.Map
        communicationStatus   % 通信状态 containers.Map
        
        % 消息处理
        messageHandlers       % 消息处理器 containers.Map
        messageBuffer         % 消息缓冲区
        messageHistory        % 消息历史记录
        
        % 同步机制
        synchronizationMode   % 同步模式 ('realtime', 'periodic', 'event_driven')
        syncInterval          % 同步间隔 (秒)
        lastSyncTime          % 最后同步时间
        
        % 安全与可靠性
        encryptionEnabled     % 是否启用加密
        messageTimeout        % 消息超时时间 (秒)
        maxRetryAttempts      % 最大重试次数
        heartbeatInterval     % 心跳间隔 (秒)
        
        % 性能监控
        communicationMetrics  % 通信性能指标
        bandwidthUsage        % 带宽使用情况
        latencyStats          % 延迟统计
        errorCount            % 错误计数
        
        % 事件处理
        eventListeners        % 事件监听器
        isActive              % 管理器是否激活
    end
    
    methods (Access = public)
        function obj = CommunicationManager(config)
            % 构造函数
            % 输入:
            %   config - 通信配置结构体
            
            if nargin < 1
                config = obj.getDefaultConfig();
            end
            
            obj.initializeCommunicationManager(config);
        end
        
        function success = startCommunication(obj)
            % 启动通信管理器
            % 输出:
            %   success - 启动是否成功
            
            try
                % 初始化网络连接
                obj.initializeNetwork();
                
                % 启动消息处理线程
                obj.startMessageProcessing();
                
                % 启动心跳机制
                obj.startHeartbeat();
                
                % 启动同步机制
                obj.startSynchronization();
                
                obj.isActive = true;
                success = true;
                
                obj.logEvent('INFO', 'Communication manager started successfully');
                
            catch ME
                obj.logEvent('ERROR', ['Failed to start communication: ' ME.message]);
                success = false;
            end
        end
        
        function success = stopCommunication(obj)
            % 停止通信管理器
            % 输出:
            %   success - 停止是否成功
            
            try
                obj.isActive = false;
                
                % 停止所有定时器
                obj.stopAllTimers();
                
                % 关闭所有连接
                obj.closeAllConnections();
                
                % 清理资源
                obj.cleanup();
                
                success = true;
                obj.logEvent('INFO', 'Communication manager stopped successfully');
                
            catch ME
                obj.logEvent('ERROR', ['Failed to stop communication: ' ME.message]);
                success = false;
            end
        end
        
        function success = registerRobot(obj, robotId, connectionInfo)
            % 注册机器人
            % 输入:
            %   robotId - 机器人ID
            %   connectionInfo - 连接信息结构体
            % 输出:
            %   success - 注册是否成功
            
            try
                % 建立连接
                connection = obj.establishConnection(robotId, connectionInfo);
                
                if ~isempty(connection)
                    obj.robotConnections(robotId) = connection;
                    obj.lastHeartbeat(robotId) = datetime('now');
                    obj.communicationStatus(robotId) = 'connected';
                    
                    % 发送注册确认消息
                    obj.sendMessage(robotId, 'REGISTER_ACK', struct('status', 'success'));
                    
                    success = true;
                    obj.logEvent('INFO', ['Robot ' robotId ' registered successfully']);
                else
                    success = false;
                    obj.logEvent('ERROR', ['Failed to establish connection for robot ' robotId]);
                end
                
            catch ME
                success = false;
                obj.logEvent('ERROR', ['Robot registration failed: ' ME.message]);
            end
        end
        
        function success = unregisterRobot(obj, robotId)
            % 注销机器人
            % 输入:
            %   robotId - 机器人ID
            % 输出:
            %   success - 注销是否成功
            
            try
                if obj.robotConnections.isKey(robotId)
                    % 发送注销消息
                    obj.sendMessage(robotId, 'UNREGISTER', struct());
                    
                    % 关闭连接
                    obj.closeConnection(robotId);
                    
                    % 移除记录
                    obj.robotConnections.remove(robotId);
                    obj.lastHeartbeat.remove(robotId);
                    obj.communicationStatus.remove(robotId);
                    
                    success = true;
                    obj.logEvent('INFO', ['Robot ' robotId ' unregistered successfully']);
                else
                    success = false;
                    obj.logEvent('WARNING', ['Robot ' robotId ' not found for unregistration']);
                end
                
            catch ME
                success = false;
                obj.logEvent('ERROR', ['Robot unregistration failed: ' ME.message]);
            end
        end
        
        function success = sendMessage(obj, targetRobotId, messageType, data, priority)
            % 发送消息给指定机器人
            % 输入:
            %   targetRobotId - 目标机器人ID
            %   messageType - 消息类型
            %   data - 消息数据
            %   priority - 消息优先级 (可选，默认为'normal')
            % 输出:
            %   success - 发送是否成功
            
            if nargin < 5
                priority = 'normal';
            end
            
            try
                % 检查连接状态
                if ~obj.isRobotConnected(targetRobotId)
                    success = false;
                    obj.logEvent('WARNING', ['Robot ' targetRobotId ' not connected']);
                    return;
                end
                
                % 构建消息
                message = obj.buildMessage(messageType, data, priority);
                
                % 发送消息
                success = obj.transmitMessage(targetRobotId, message);
                
                if success
                    % 记录消息历史
                    obj.recordMessage('sent', targetRobotId, message);
                    
                    % 更新性能指标
                    obj.updateCommunicationMetrics('message_sent');
                else
                    obj.logEvent('ERROR', ['Failed to send message to robot ' targetRobotId]);
                end
                
            catch ME
                success = false;
                obj.logEvent('ERROR', ['Message sending failed: ' ME.message]);
            end
        end
        
        function success = broadcastMessage(obj, messageType, data, excludeRobots)
            % 广播消息给所有连接的机器人
            % 输入:
            %   messageType - 消息类型
            %   data - 消息数据
            %   excludeRobots - 排除的机器人ID列表 (可选)
            % 输出:
            %   success - 广播是否成功
            
            if nargin < 4
                excludeRobots = {};
            end
            
            try
                robotIds = keys(obj.robotConnections);
                successCount = 0;
                
                for i = 1:length(robotIds)
                    robotId = robotIds{i};
                    
                    % 检查是否在排除列表中
                    if ~ismember(robotId, excludeRobots)
                        if obj.sendMessage(robotId, messageType, data)
                            successCount = successCount + 1;
                        end
                    end
                end
                
                success = successCount > 0;
                obj.logEvent('INFO', ['Broadcast message sent to ' num2str(successCount) ' robots']);
                
            catch ME
                success = false;
                obj.logEvent('ERROR', ['Broadcast failed: ' ME.message]);
            end
        end
        
        function success = synchronizeRobotStates(obj, robotStates)
            % 同步机器人状态信息
            % 输入:
            %   robotStates - 机器人状态信息 containers.Map
            % 输出:
            %   success - 同步是否成功
            
            try
                % 构建同步消息
                syncData = struct();
                syncData.timestamp = datetime('now');
                syncData.states = containers.Map();
                
                robotIds = keys(robotStates);
                for i = 1:length(robotIds)
                    robotId = robotIds{i};
                    syncData.states(robotId) = robotStates(robotId);
                end
                
                % 广播同步消息
                success = obj.broadcastMessage('STATE_SYNC', syncData);
                
                if success
                    obj.lastSyncTime = datetime('now');
                    obj.updateCommunicationMetrics('sync_completed');
                end
                
            catch ME
                success = false;
                obj.logEvent('ERROR', ['State synchronization failed: ' ME.message]);
            end
        end
        
        function success = sendCommand(obj, targetRobotId, command, parameters)
            % 发送控制指令给指定机器人
            % 输入:
            %   targetRobotId - 目标机器人ID
            %   command - 指令类型
            %   parameters - 指令参数
            % 输出:
            %   success - 发送是否成功
            
            try
                commandData = struct();
                commandData.command = command;
                commandData.parameters = parameters;
                commandData.timestamp = datetime('now');
                commandData.commandId = obj.generateCommandId();
                
                success = obj.sendMessage(targetRobotId, 'COMMAND', commandData, 'high');
                
                if success
                    obj.logEvent('INFO', ['Command sent to robot ' targetRobotId ': ' command]);
                end
                
            catch ME
                success = false;
                obj.logEvent('ERROR', ['Command sending failed: ' ME.message]);
            end
        end
        
        function messages = receiveMessages(obj, robotId, messageType)
            % 接收来自指定机器人的消息
            % 输入:
            %   robotId - 机器人ID (可选，为空则接收所有)
            %   messageType - 消息类型 (可选，为空则接收所有类型)
            % 输出:
            %   messages - 消息列表
            
            if nargin < 2
                robotId = '';
            end
            if nargin < 3
                messageType = '';
            end
            
            try
                messages = obj.processIncomingMessages(robotId, messageType);
                
                % 更新性能指标
                if ~isempty(messages)
                    obj.updateCommunicationMetrics('messages_received', length(messages));
                end
                
            catch ME
                messages = {};
                obj.logEvent('ERROR', ['Message receiving failed: ' ME.message]);
            end
        end
        
        function status = getRobotCommunicationStatus(obj, robotId)
            % 获取机器人通信状态
            % 输入:
            %   robotId - 机器人ID
            % 输出:
            %   status - 通信状态结构体
            
            if obj.robotConnections.isKey(robotId)
                status = struct();
                status.robotId = robotId;
                status.connectionStatus = obj.communicationStatus(robotId);
                status.lastHeartbeat = obj.lastHeartbeat(robotId);
                status.latency = obj.calculateLatency(robotId);
                status.messagesSent = obj.getMessageCount(robotId, 'sent');
                status.messagesReceived = obj.getMessageCount(robotId, 'received');
                status.errorCount = obj.getErrorCount(robotId);
            else
                status = struct('robotId', robotId, 'connectionStatus', 'not_connected');
            end
        end
        
        function metrics = getCommunicationMetrics(obj)
            % 获取通信性能指标
            % 输出:
            %   metrics - 性能指标结构体
            
            metrics = obj.communicationMetrics;
            metrics.connectedRobots = length(keys(obj.robotConnections));
            metrics.averageLatency = obj.calculateAverageLatency();
            metrics.totalBandwidthUsage = sum(values(obj.bandwidthUsage));
            metrics.uptime = obj.calculateUptime();
        end
        
        function success = updateConfiguration(obj, newConfig)
            % 更新通信配置
            % 输入:
            %   newConfig - 新的配置参数
            % 输出:
            %   success - 更新是否成功
            
            try
                % 验证配置
                if obj.validateConfiguration(newConfig)
                    % 应用新配置
                    obj.applyConfiguration(newConfig);
                    success = true;
                    obj.logEvent('INFO', 'Communication configuration updated');
                else
                    success = false;
                    obj.logEvent('ERROR', 'Invalid configuration provided');
                end
                
            catch ME
                success = false;
                obj.logEvent('ERROR', ['Configuration update failed: ' ME.message]);
            end
        end
    end
    
    methods (Access = private)
        function initializeCommunicationManager(obj, config)
            % 初始化通信管理器
            
            % 设置基本配置
            obj.communicationProtocol = config.protocol;
            obj.networkConfig = config.network;
            obj.synchronizationMode = config.synchronization.mode;
            obj.syncInterval = config.synchronization.interval;
            
            % 初始化数据结构
            obj.robotConnections = containers.Map();
            obj.lastHeartbeat = containers.Map();
            obj.communicationStatus = containers.Map();
            obj.messageHandlers = containers.Map();
            obj.messageBuffer = {};
            obj.messageHistory = {};
            obj.eventListeners = {};
            
            % 设置安全参数
            obj.encryptionEnabled = config.security.encryption;
            obj.messageTimeout = config.reliability.timeout;
            obj.maxRetryAttempts = config.reliability.maxRetries;
            obj.heartbeatInterval = config.reliability.heartbeatInterval;
            
            % 初始化性能监控
            obj.communicationMetrics = struct();
            obj.communicationMetrics.startTime = datetime('now');
            obj.communicationMetrics.messagesSent = 0;
            obj.communicationMetrics.messagesReceived = 0;
            obj.communicationMetrics.errorsOccurred = 0;
            obj.bandwidthUsage = containers.Map();
            obj.latencyStats = containers.Map();
            obj.errorCount = containers.Map();
            
            obj.isActive = false;
            
            % 注册默认消息处理器
            obj.registerDefaultMessageHandlers();
        end
        
        function config = getDefaultConfig(obj)
            % 获取默认配置
            
            config = struct();
            config.protocol = 'tcp';
            config.network = struct('port', 8080, 'timeout', 5);
            config.synchronization = struct('mode', 'periodic', 'interval', 0.1);
            config.security = struct('encryption', false);
            config.reliability = struct('timeout', 5, 'maxRetries', 3, 'heartbeatInterval', 1);
        end
        
        function registerDefaultMessageHandlers(obj)
            % 注册默认消息处理器
            
            obj.messageHandlers('HEARTBEAT') = @obj.handleHeartbeat;
            obj.messageHandlers('STATE_UPDATE') = @obj.handleStateUpdate;
            obj.messageHandlers('COMMAND_ACK') = @obj.handleCommandAck;
            obj.messageHandlers('ERROR_REPORT') = @obj.handleErrorReport;
        end
        
        function handleHeartbeat(obj, robotId, message)
            % 处理心跳消息
            
            obj.lastHeartbeat(robotId) = datetime('now');
            obj.communicationStatus(robotId) = 'active';
        end
        
        function handleStateUpdate(obj, robotId, message)
            % 处理状态更新消息
            
            % 触发状态更新事件
            obj.triggerEvent('robot_state_updated', robotId, message.data);
        end
        
        function handleCommandAck(obj, robotId, message)
            % 处理指令确认消息
            
            obj.logEvent('INFO', ['Command acknowledged by robot ' robotId]);
        end
        
        function handleErrorReport(obj, robotId, message)
            % 处理错误报告消息
            
            obj.errorCount(robotId) = obj.getErrorCount(robotId) + 1;
            obj.logEvent('ERROR', ['Error reported by robot ' robotId ': ' message.data.error]);
        end
        
        function logEvent(obj, level, message)
            % 记录事件日志
            
            timestamp = datetime('now');
            fprintf('[%s] %s: %s\n', timestamp, level, message);
        end
    end
end