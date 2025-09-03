classdef SystemStatusMonitor < handle
    % SystemStatusMonitor - 系统状态监控器
    % 用于ABU2026机器人路径规划系统的实时状态监控
    % 支持系统性能、资源使用、错误检测等监控功能
    
    properties (Access = private)
        % 监控配置
        config = struct(...
            'updateInterval', 1.0, ...          % 更新间隔(秒)
            'historyLength', 1000, ...           % 历史数据长度
            'alertThresholds', struct(...        % 报警阈值
                'cpuUsage', 80, ...
                'memoryUsage', 85, ...
                'diskUsage', 90, ...
                'networkLatency', 100, ...
                'errorRate', 0.05 ...
            ), ...
            'enableAlerts', true, ...            % 启用报警
            'enableLogging', true, ...           % 启用日志
            'logLevel', 'INFO' ...               % 日志级别
        );
        
        % 系统状态数据
        systemStatus = struct(...
            'timestamp', [], ...
            'cpuUsage', [], ...                  % CPU使用率(%)
            'memoryUsage', [], ...               % 内存使用率(%)
            'diskUsage', [], ...                 % 磁盘使用率(%)
            'networkLatency', [], ...            % 网络延迟(ms)
            'activeProcesses', [], ...           % 活跃进程数
            'systemLoad', [], ...                % 系统负载
            'temperature', [] ...                % 系统温度
        );
        
        % 应用状态数据
        applicationStatus = struct(...
            'timestamp', [], ...
            'robotCount', [], ...                % 机器人数量
            'activeRobots', [], ...              % 活跃机器人数
            'planningSuccess', [], ...           % 规划成功率
            'executionSuccess', [], ...          % 执行成功率
            'averageLatency', [], ...            % 平均延迟
            'errorCount', [], ...                % 错误计数
            'warningCount', [] ...               % 警告计数
        );
        
        % 性能指标
        performanceMetrics = struct(...
            'planningTime', struct(...
                'current', 0, ...
                'average', 0, ...
                'maximum', 0, ...
                'minimum', inf ...
            ), ...
            'executionTime', struct(...
                'current', 0, ...
                'average', 0, ...
                'maximum', 0, ...
                'minimum', inf ...
            ), ...
            'throughput', struct(...
                'current', 0, ...
                'average', 0, ...
                'maximum', 0 ...
            ), ...
            'reliability', struct(...
                'uptime', 0, ...
                'successRate', 0, ...
                'errorRate', 0 ...
            ) ...
        );
        
        % 报警状态
        alertStatus = struct(...
            'activeAlerts', {{}}, ...            % 活跃报警
            'alertHistory', {{}}, ...            % 报警历史
            'lastAlertTime', [], ...             % 最后报警时间
            'alertCount', 0 ...                  % 报警计数
        );
        
        % 监控状态
        isRunning = false
        isPaused = false
        startTime = []
        lastUpdateTime = []
        
        % 定时器
        updateTimer = []
        
        % 数据缓存
        dataBuffer = struct(...
            'system', [], ...
            'application', [], ...
            'performance', [] ...
        );
        
        % 统计信息
        statistics = struct(...
            'totalUpdates', 0, ...
            'totalAlerts', 0, ...
            'totalErrors', 0, ...
            'averageUpdateTime', 0, ...
            'dataPoints', 0 ...
        );
        
        % 回调函数
        callbacks = struct(...
            'onStatusUpdate', [], ...
            'onAlert', [], ...
            'onError', [], ...
            'onPerformanceChange', [] ...
        );
        
        % 日志记录器
        logger = []
    end
    
    methods (Access = public)
        function obj = SystemStatusMonitor(config)
            % 构造函数
            % 输入: config - 监控配置参数
            
            if nargin > 0 && isstruct(config)
                obj.config = obj.mergeStructs(obj.config, config);
            end
            
            obj.initializeMonitor();
            obj.initializeLogger();
            
            fprintf('SystemStatusMonitor initialized successfully\n');
        end
        
        function delete(obj)
            % 析构函数
            
            obj.stop();
        end
        
        function start(obj)
            % 启动监控
            
            if obj.isRunning
                fprintf('Monitor is already running\n');
                return;
            end
            
            try
                obj.isRunning = true;
                obj.isPaused = false;
                obj.startTime = datetime('now');
                obj.lastUpdateTime = obj.startTime;
                
                % 启动定时器
                obj.updateTimer = timer(...
                    'ExecutionMode', 'fixedRate', ...
                    'Period', obj.config.updateInterval, ...
                    'TimerFcn', @obj.updateStatus);
                
                start(obj.updateTimer);
                
                obj.logMessage('INFO', 'System status monitor started');
                fprintf('System status monitor started\n');
                
            catch ME
                obj.isRunning = false;
                obj.logMessage('ERROR', ['Failed to start monitor: ' ME.message]);
                rethrow(ME);
            end
        end
        
        function stop(obj)
            % 停止监控
            
            if ~obj.isRunning
                return;
            end
            
            try
                obj.isRunning = false;
                obj.isPaused = false;
                
                % 停止定时器
                if ~isempty(obj.updateTimer) && isvalid(obj.updateTimer)
                    stop(obj.updateTimer);
                    delete(obj.updateTimer);
                    obj.updateTimer = [];
                end
                
                obj.logMessage('INFO', 'System status monitor stopped');
                fprintf('System status monitor stopped\n');
                
            catch ME
                obj.logMessage('ERROR', ['Failed to stop monitor: ' ME.message]);
                fprintf('Error stopping monitor: %s\n', ME.message);
            end
        end
        
        function pause(obj)
            % 暂停监控
            
            if ~obj.isRunning || obj.isPaused
                return;
            end
            
            obj.isPaused = true;
            
            if ~isempty(obj.updateTimer) && isvalid(obj.updateTimer)
                stop(obj.updateTimer);
            end
            
            obj.logMessage('INFO', 'System status monitor paused');
            fprintf('System status monitor paused\n');
        end
        
        function resume(obj)
            % 恢复监控
            
            if ~obj.isRunning || ~obj.isPaused
                return;
            end
            
            obj.isPaused = false;
            
            if ~isempty(obj.updateTimer) && isvalid(obj.updateTimer)
                start(obj.updateTimer);
            end
            
            obj.logMessage('INFO', 'System status monitor resumed');
            fprintf('System status monitor resumed\n');
        end
        
        function status = getSystemStatus(obj)
            % 获取系统状态
            % 输出: status - 系统状态数据
            
            status = obj.systemStatus;
        end
        
        function status = getApplicationStatus(obj)
            % 获取应用状态
            % 输出: status - 应用状态数据
            
            status = obj.applicationStatus;
        end
        
        function metrics = getPerformanceMetrics(obj)
            % 获取性能指标
            % 输出: metrics - 性能指标数据
            
            metrics = obj.performanceMetrics;
        end
        
        function alerts = getActiveAlerts(obj)
            % 获取活跃报警
            % 输出: alerts - 活跃报警列表
            
            alerts = obj.alertStatus.activeAlerts;
        end
        
        function stats = getStatistics(obj)
            % 获取统计信息
            % 输出: stats - 统计信息
            
            stats = obj.statistics;
            stats.uptime = seconds(datetime('now') - obj.startTime);
            stats.isRunning = obj.isRunning;
            stats.isPaused = obj.isPaused;
        end
        
        function setCallback(obj, callbackName, callbackFunc)
            % 设置回调函数
            % 输入: callbackName - 回调函数名称
            %       callbackFunc - 回调函数句柄
            
            if isfield(obj.callbacks, callbackName)
                obj.callbacks.(callbackName) = callbackFunc;
            else
                warning('Unknown callback name: %s', callbackName);
            end
        end
        
        function updateConfiguration(obj, config)
            % 更新配置
            % 输入: config - 新配置参数
            
            if isstruct(config)
                obj.config = obj.mergeStructs(obj.config, config);
                
                % 如果监控正在运行，重启定时器
                if obj.isRunning && ~obj.isPaused
                    obj.stop();
                    obj.start();
                end
                
                obj.logMessage('INFO', 'Configuration updated');
            end
        end
        
        function clearHistory(obj)
            % 清除历史数据
            
            obj.systemStatus.timestamp = [];
            obj.systemStatus.cpuUsage = [];
            obj.systemStatus.memoryUsage = [];
            obj.systemStatus.diskUsage = [];
            obj.systemStatus.networkLatency = [];
            obj.systemStatus.activeProcesses = [];
            obj.systemStatus.systemLoad = [];
            obj.systemStatus.temperature = [];
            
            obj.applicationStatus.timestamp = [];
            obj.applicationStatus.robotCount = [];
            obj.applicationStatus.activeRobots = [];
            obj.applicationStatus.planningSuccess = [];
            obj.applicationStatus.executionSuccess = [];
            obj.applicationStatus.averageLatency = [];
            obj.applicationStatus.errorCount = [];
            obj.applicationStatus.warningCount = [];
            
            obj.alertStatus.alertHistory = {};
            
            obj.statistics.totalUpdates = 0;
            obj.statistics.dataPoints = 0;
            
            obj.logMessage('INFO', 'History data cleared');
            fprintf('History data cleared\n');
        end
        
        function exportData(obj, filename)
            % 导出监控数据
            % 输入: filename - 导出文件名
            
            try
                if nargin < 2
                    filename = sprintf('system_monitor_data_%s.mat', ...
                        datestr(now, 'yyyymmdd_HHMMSS'));
                end
                
                data = struct();
                data.systemStatus = obj.systemStatus;
                data.applicationStatus = obj.applicationStatus;
                data.performanceMetrics = obj.performanceMetrics;
                data.alertStatus = obj.alertStatus;
                data.statistics = obj.getStatistics();
                data.config = obj.config;
                data.exportTime = datetime('now');
                
                save(filename, 'data');
                
                obj.logMessage('INFO', ['Data exported to: ' filename]);
                fprintf('Data exported to: %s\n', filename);
                
            catch ME
                obj.logMessage('ERROR', ['Failed to export data: ' ME.message]);
                error('Failed to export data: %s', ME.message);
            end
        end
        
        function reportSystemEvent(obj, eventType, eventData)
            % 报告系统事件
            % 输入: eventType - 事件类型
            %       eventData - 事件数据
            
            try
                timestamp = datetime('now');
                
                switch lower(eventType)
                    case 'robot_added'
                        obj.updateApplicationMetric('robotCount', eventData.robotCount);
                        
                    case 'robot_removed'
                        obj.updateApplicationMetric('robotCount', eventData.robotCount);
                        
                    case 'planning_completed'
                        obj.updatePerformanceMetric('planningTime', eventData.planningTime);
                        obj.updateApplicationMetric('planningSuccess', eventData.success);
                        
                    case 'execution_completed'
                        obj.updatePerformanceMetric('executionTime', eventData.executionTime);
                        obj.updateApplicationMetric('executionSuccess', eventData.success);
                        
                    case 'error_occurred'
                        obj.updateApplicationMetric('errorCount', 1, true);
                        obj.checkErrorRateAlert();
                        
                    case 'warning_occurred'
                        obj.updateApplicationMetric('warningCount', 1, true);
                        
                    otherwise
                        obj.logMessage('WARNING', ['Unknown event type: ' eventType]);
                end
                
                obj.logMessage('DEBUG', sprintf('System event reported: %s', eventType));
                
            catch ME
                obj.logMessage('ERROR', ['Failed to report system event: ' ME.message]);
            end
        end
    end
    
    methods (Access = private)
        function initializeMonitor(obj)
            % 初始化监控器
            
            % 初始化数据结构
            obj.systemStatus.timestamp = datetime.empty;
            obj.systemStatus.cpuUsage = double.empty;
            obj.systemStatus.memoryUsage = double.empty;
            obj.systemStatus.diskUsage = double.empty;
            obj.systemStatus.networkLatency = double.empty;
            obj.systemStatus.activeProcesses = double.empty;
            obj.systemStatus.systemLoad = double.empty;
            obj.systemStatus.temperature = double.empty;
            
            obj.applicationStatus.timestamp = datetime.empty;
            obj.applicationStatus.robotCount = double.empty;
            obj.applicationStatus.activeRobots = double.empty;
            obj.applicationStatus.planningSuccess = double.empty;
            obj.applicationStatus.executionSuccess = double.empty;
            obj.applicationStatus.averageLatency = double.empty;
            obj.applicationStatus.errorCount = double.empty;
            obj.applicationStatus.warningCount = double.empty;
            
            % 初始化性能指标
            obj.performanceMetrics.planningTime.minimum = inf;
            obj.performanceMetrics.executionTime.minimum = inf;
            
            % 初始化统计信息
            obj.statistics.totalUpdates = 0;
            obj.statistics.totalAlerts = 0;
            obj.statistics.totalErrors = 0;
            obj.statistics.averageUpdateTime = 0;
            obj.statistics.dataPoints = 0;
        end
        
        function initializeLogger(obj)
            % 初始化日志记录器
            
            if obj.config.enableLogging
                % 简化的日志记录器实现
                obj.logger = struct(...
                    'enabled', true, ...
                    'level', obj.config.logLevel, ...
                    'messages', {{}} ...
                );
            end
        end
        
        function updateStatus(obj, ~, ~)
            % 定时器回调 - 更新状态
            
            if ~obj.isRunning || obj.isPaused
                return;
            end
            
            try
                updateStartTime = tic;
                
                % 更新系统状态
                obj.updateSystemStatus();
                
                % 更新应用状态
                obj.updateApplicationStatus();
                
                % 检查报警条件
                obj.checkAlerts();
                
                % 维护历史数据长度
                obj.maintainHistoryLength();
                
                % 更新统计信息
                obj.statistics.totalUpdates = obj.statistics.totalUpdates + 1;
                obj.statistics.averageUpdateTime = toc(updateStartTime);
                obj.lastUpdateTime = datetime('now');
                
                % 触发状态更新回调
                if ~isempty(obj.callbacks.onStatusUpdate)
                    obj.callbacks.onStatusUpdate(obj.systemStatus, obj.applicationStatus);
                end
                
            catch ME
                obj.statistics.totalErrors = obj.statistics.totalErrors + 1;
                obj.logMessage('ERROR', ['Status update failed: ' ME.message]);
                
                if ~isempty(obj.callbacks.onError)
                    obj.callbacks.onError(ME);
                end
            end
        end
        
        function updateSystemStatus(obj)
            % 更新系统状态
            
            timestamp = datetime('now');
            
            % 获取系统信息（简化实现）
            cpuUsage = obj.getCPUUsage();
            memoryUsage = obj.getMemoryUsage();
            diskUsage = obj.getDiskUsage();
            networkLatency = obj.getNetworkLatency();
            activeProcesses = obj.getActiveProcesses();
            systemLoad = obj.getSystemLoad();
            temperature = obj.getSystemTemperature();
            
            % 添加到历史数据
            obj.systemStatus.timestamp(end+1) = timestamp;
            obj.systemStatus.cpuUsage(end+1) = cpuUsage;
            obj.systemStatus.memoryUsage(end+1) = memoryUsage;
            obj.systemStatus.diskUsage(end+1) = diskUsage;
            obj.systemStatus.networkLatency(end+1) = networkLatency;
            obj.systemStatus.activeProcesses(end+1) = activeProcesses;
            obj.systemStatus.systemLoad(end+1) = systemLoad;
            obj.systemStatus.temperature(end+1) = temperature;
            
            obj.statistics.dataPoints = obj.statistics.dataPoints + 1;
        end
        
        function updateApplicationStatus(obj)
            % 更新应用状态
            
            timestamp = datetime('now');
            
            % 获取应用信息（简化实现）
            robotCount = obj.getRobotCount();
            activeRobots = obj.getActiveRobots();
            planningSuccess = obj.getPlanningSuccessRate();
            executionSuccess = obj.getExecutionSuccessRate();
            averageLatency = obj.getAverageLatency();
            errorCount = obj.getErrorCount();
            warningCount = obj.getWarningCount();
            
            % 添加到历史数据
            obj.applicationStatus.timestamp(end+1) = timestamp;
            obj.applicationStatus.robotCount(end+1) = robotCount;
            obj.applicationStatus.activeRobots(end+1) = activeRobots;
            obj.applicationStatus.planningSuccess(end+1) = planningSuccess;
            obj.applicationStatus.executionSuccess(end+1) = executionSuccess;
            obj.applicationStatus.averageLatency(end+1) = averageLatency;
            obj.applicationStatus.errorCount(end+1) = errorCount;
            obj.applicationStatus.warningCount(end+1) = warningCount;
        end
        
        function checkAlerts(obj)
            % 检查报警条件
            
            if ~obj.config.enableAlerts
                return;
            end
            
            currentTime = datetime('now');
            newAlerts = {};
            
            % 检查CPU使用率
            if ~isempty(obj.systemStatus.cpuUsage)
                currentCPU = obj.systemStatus.cpuUsage(end);
                if currentCPU > obj.config.alertThresholds.cpuUsage
                    alert = obj.createAlert('HIGH_CPU_USAGE', ...
                        sprintf('CPU usage: %.1f%%', currentCPU), currentTime);
                    newAlerts{end+1} = alert;
                end
            end
            
            % 检查内存使用率
            if ~isempty(obj.systemStatus.memoryUsage)
                currentMemory = obj.systemStatus.memoryUsage(end);
                if currentMemory > obj.config.alertThresholds.memoryUsage
                    alert = obj.createAlert('HIGH_MEMORY_USAGE', ...
                        sprintf('Memory usage: %.1f%%', currentMemory), currentTime);
                    newAlerts{end+1} = alert;
                end
            end
            
            % 检查磁盘使用率
            if ~isempty(obj.systemStatus.diskUsage)
                currentDisk = obj.systemStatus.diskUsage(end);
                if currentDisk > obj.config.alertThresholds.diskUsage
                    alert = obj.createAlert('HIGH_DISK_USAGE', ...
                        sprintf('Disk usage: %.1f%%', currentDisk), currentTime);
                    newAlerts{end+1} = alert;
                end
            end
            
            % 检查网络延迟
            if ~isempty(obj.systemStatus.networkLatency)
                currentLatency = obj.systemStatus.networkLatency(end);
                if currentLatency > obj.config.alertThresholds.networkLatency
                    alert = obj.createAlert('HIGH_NETWORK_LATENCY', ...
                        sprintf('Network latency: %.1f ms', currentLatency), currentTime);
                    newAlerts{end+1} = alert;
                end
            end
            
            % 处理新报警
            for i = 1:length(newAlerts)
                obj.processAlert(newAlerts{i});
            end
        end
        
        function checkErrorRateAlert(obj)
            % 检查错误率报警
            
            if ~obj.config.enableAlerts || isempty(obj.applicationStatus.errorCount)
                return;
            end
            
            % 计算最近的错误率
            recentWindow = min(100, length(obj.applicationStatus.errorCount));
            if recentWindow > 10
                recentErrors = sum(obj.applicationStatus.errorCount(end-recentWindow+1:end));
                errorRate = recentErrors / recentWindow;
                
                if errorRate > obj.config.alertThresholds.errorRate
                    alert = obj.createAlert('HIGH_ERROR_RATE', ...
                        sprintf('Error rate: %.2f%%', errorRate * 100), datetime('now'));
                    obj.processAlert(alert);
                end
            end
        end
        
        function alert = createAlert(obj, type, message, timestamp)
            % 创建报警
            
            alert = struct(...
                'id', obj.generateAlertID(), ...
                'type', type, ...
                'message', message, ...
                'timestamp', timestamp, ...
                'severity', obj.getAlertSeverity(type), ...
                'acknowledged', false ...
            );
        end
        
        function processAlert(obj, alert)
            % 处理报警
            
            % 检查是否已存在相同类型的活跃报警
            existingAlert = false;
            for i = 1:length(obj.alertStatus.activeAlerts)
                if strcmp(obj.alertStatus.activeAlerts{i}.type, alert.type)
                    existingAlert = true;
                    break;
                end
            end
            
            if ~existingAlert
                % 添加到活跃报警
                obj.alertStatus.activeAlerts{end+1} = alert;
                obj.alertStatus.lastAlertTime = alert.timestamp;
                obj.alertStatus.alertCount = obj.alertStatus.alertCount + 1;
                obj.statistics.totalAlerts = obj.statistics.totalAlerts + 1;
                
                % 添加到报警历史
                obj.alertStatus.alertHistory{end+1} = alert;
                
                % 记录日志
                obj.logMessage('ALERT', sprintf('[%s] %s', alert.type, alert.message));
                
                % 触发报警回调
                if ~isempty(obj.callbacks.onAlert)
                    obj.callbacks.onAlert(alert);
                end
            end
        end
        
        function maintainHistoryLength(obj)
            % 维护历史数据长度
            
            maxLength = obj.config.historyLength;
            
            % 维护系统状态历史
            if length(obj.systemStatus.timestamp) > maxLength
                excess = length(obj.systemStatus.timestamp) - maxLength;
                obj.systemStatus.timestamp(1:excess) = [];
                obj.systemStatus.cpuUsage(1:excess) = [];
                obj.systemStatus.memoryUsage(1:excess) = [];
                obj.systemStatus.diskUsage(1:excess) = [];
                obj.systemStatus.networkLatency(1:excess) = [];
                obj.systemStatus.activeProcesses(1:excess) = [];
                obj.systemStatus.systemLoad(1:excess) = [];
                obj.systemStatus.temperature(1:excess) = [];
            end
            
            % 维护应用状态历史
            if length(obj.applicationStatus.timestamp) > maxLength
                excess = length(obj.applicationStatus.timestamp) - maxLength;
                obj.applicationStatus.timestamp(1:excess) = [];
                obj.applicationStatus.robotCount(1:excess) = [];
                obj.applicationStatus.activeRobots(1:excess) = [];
                obj.applicationStatus.planningSuccess(1:excess) = [];
                obj.applicationStatus.executionSuccess(1:excess) = [];
                obj.applicationStatus.averageLatency(1:excess) = [];
                obj.applicationStatus.errorCount(1:excess) = [];
                obj.applicationStatus.warningCount(1:excess) = [];
            end
            
            % 维护报警历史
            if length(obj.alertStatus.alertHistory) > maxLength
                excess = length(obj.alertStatus.alertHistory) - maxLength;
                obj.alertStatus.alertHistory(1:excess) = [];
            end
        end
        
        function updateApplicationMetric(obj, metricName, value, isIncrement)
            % 更新应用指标
            
            if nargin < 4
                isIncrement = false;
            end
            
            if isIncrement && ~isempty(obj.applicationStatus.(metricName))
                obj.applicationStatus.(metricName)(end) = ...
                    obj.applicationStatus.(metricName)(end) + value;
            else
                if isempty(obj.applicationStatus.timestamp)
                    obj.applicationStatus.timestamp(1) = datetime('now');
                end
                
                if length(obj.applicationStatus.(metricName)) < length(obj.applicationStatus.timestamp)
                    obj.applicationStatus.(metricName)(end+1) = value;
                else
                    obj.applicationStatus.(metricName)(end) = value;
                end
            end
        end
        
        function updatePerformanceMetric(obj, metricType, value)
            % 更新性能指标
            
            if isfield(obj.performanceMetrics, metricType)
                metric = obj.performanceMetrics.(metricType);
                
                metric.current = value;
                metric.maximum = max(metric.maximum, value);
                metric.minimum = min(metric.minimum, value);
                
                % 计算平均值（简化实现）
                if metric.average == 0
                    metric.average = value;
                else
                    metric.average = (metric.average + value) / 2;
                end
                
                obj.performanceMetrics.(metricType) = metric;
                
                % 触发性能变化回调
                if ~isempty(obj.callbacks.onPerformanceChange)
                    obj.callbacks.onPerformanceChange(metricType, metric);
                end
            end
        end
        
        % 系统信息获取方法（简化实现）
        function usage = getCPUUsage(obj)
            % 获取CPU使用率
            usage = rand() * 100; % 模拟数据
        end
        
        function usage = getMemoryUsage(obj)
            % 获取内存使用率
            usage = rand() * 100; % 模拟数据
        end
        
        function usage = getDiskUsage(obj)
            % 获取磁盘使用率
            usage = rand() * 100; % 模拟数据
        end
        
        function latency = getNetworkLatency(obj)
            % 获取网络延迟
            latency = rand() * 200; % 模拟数据
        end
        
        function count = getActiveProcesses(obj)
            % 获取活跃进程数
            count = randi([50, 200]); % 模拟数据
        end
        
        function load = getSystemLoad(obj)
            % 获取系统负载
            load = rand() * 4; % 模拟数据
        end
        
        function temp = getSystemTemperature(obj)
            % 获取系统温度
            temp = 30 + rand() * 40; % 模拟数据
        end
        
        function count = getRobotCount(obj)
            % 获取机器人数量
            count = 2; % 模拟数据
        end
        
        function count = getActiveRobots(obj)
            % 获取活跃机器人数
            count = randi([1, 2]); % 模拟数据
        end
        
        function rate = getPlanningSuccessRate(obj)
            % 获取规划成功率
            rate = 0.8 + rand() * 0.2; % 模拟数据
        end
        
        function rate = getExecutionSuccessRate(obj)
            % 获取执行成功率
            rate = 0.85 + rand() * 0.15; % 模拟数据
        end
        
        function latency = getAverageLatency(obj)
            % 获取平均延迟
            latency = rand() * 100; % 模拟数据
        end
        
        function count = getErrorCount(obj)
            % 获取错误计数
            count = randi([0, 5]); % 模拟数据
        end
        
        function count = getWarningCount(obj)
            % 获取警告计数
            count = randi([0, 10]); % 模拟数据
        end
        
        function id = generateAlertID(obj)
            % 生成报警ID
            id = sprintf('ALERT_%s_%d', datestr(now, 'yyyymmdd_HHMMSS'), randi(9999));
        end
        
        function severity = getAlertSeverity(obj, alertType)
            % 获取报警严重程度
            
            switch alertType
                case {'HIGH_CPU_USAGE', 'HIGH_MEMORY_USAGE'}
                    severity = 'WARNING';
                case {'HIGH_DISK_USAGE', 'HIGH_NETWORK_LATENCY'}
                    severity = 'WARNING';
                case 'HIGH_ERROR_RATE'
                    severity = 'CRITICAL';
                otherwise
                    severity = 'INFO';
            end
        end
        
        function merged = mergeStructs(obj, struct1, struct2)
            % 合并结构体
            
            merged = struct1;
            fields = fieldnames(struct2);
            
            for i = 1:length(fields)
                field = fields{i};
                if isstruct(struct2.(field)) && isfield(merged, field) && isstruct(merged.(field))
                    merged.(field) = obj.mergeStructs(merged.(field), struct2.(field));
                else
                    merged.(field) = struct2.(field);
                end
            end
        end
        
        function logMessage(obj, level, message)
            % 记录日志消息
            
            if ~obj.config.enableLogging || isempty(obj.logger)
                return;
            end
            
            timestamp = datetime('now');
            logEntry = sprintf('[%s] %s: %s', datestr(timestamp, 'yyyy-mm-dd HH:MM:SS'), level, message);
            
            obj.logger.messages{end+1} = logEntry;
            
            % 限制日志消息数量
            if length(obj.logger.messages) > 1000
                obj.logger.messages(1:100) = [];
            end
            
            % 输出到控制台（根据日志级别）
            if obj.shouldLogLevel(level)
                fprintf('%s\n', logEntry);
            end
        end
        
        function should = shouldLogLevel(obj, level)
            % 检查是否应该记录该级别的日志
            
            levels = {'DEBUG', 'INFO', 'WARNING', 'ERROR', 'CRITICAL', 'ALERT'};
            currentLevelIdx = find(strcmp(levels, obj.config.logLevel));
            messageLevelIdx = find(strcmp(levels, level));
            
            should = messageLevelIdx >= currentLevelIdx;
        end
    end
end