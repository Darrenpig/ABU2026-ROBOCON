classdef MonitorDisplayGUI < handle
    % MonitorDisplayGUI - 监控显示图形用户界面
    % 用于ABU2026机器人路径规划系统的实时监控显示
    % 支持机器人状态、系统性能、传感器数据等监控功能
    
    properties (Access = private)
        % GUI组件
        mainFigure              % 主窗口
        tabGroup                % 标签组
        
        % 标签页
        robotStatusTab          % 机器人状态标签页
        systemPerformanceTab    % 系统性能标签页
        sensorDataTab           % 传感器数据标签页
        pathPlanningTab         % 路径规划标签页
        logTab                  % 日志标签页
        
        % 机器人状态组件
        robotTable              % 机器人状态表
        robotPositionAxes       % 机器人位置图
        robotVelocityAxes       % 机器人速度图
        robotBatteryGauge       % 电池电量仪表
        
        % 系统性能组件
        cpuUsageAxes            % CPU使用率图
        memoryUsageAxes         % 内存使用率图
        networkLatencyAxes      % 网络延迟图
        performanceTable        % 性能指标表
        
        % 传感器数据组件
        lidarAxes               % 激光雷达数据图
        cameraAxes              % 摄像头数据图
        imuAxes                 % IMU数据图
        sensorStatusTable       % 传感器状态表
        
        % 路径规划组件
        pathAxes                % 路径显示图
        algorithmStatusTable    % 算法状态表
        planningMetricsAxes     % 规划指标图
        
        % 日志组件
        logListBox              % 日志列表框
        logFilterPopup          % 日志过滤器
        logSearchEdit           % 日志搜索框
        
        % 数据缓存
        dataBuffer = struct(...
            'robotStates', [], ...
            'performanceMetrics', [], ...
            'sensorData', [], ...
            'pathData', [], ...
            'logEntries', [] ...
        );
        
        % 显示配置
        displayConfig = struct(...
            'updateRate', 10, ...           % Hz
            'bufferSize', 1000, ...
            'autoScale', true, ...
            'showGrid', true, ...
            'colorScheme', 'default', ...
            'fontSize', 10, ...
            'lineWidth', 2, ...
            'markerSize', 8 ...
        );
        
        % 颜色配置
        colorConfig = struct(...
            'robot1', [1, 0, 0], ...        % 红色
            'robot2', [0, 0, 1], ...        % 蓝色
            'path', [0, 1, 0], ...          % 绿色
            'obstacle', [0.5, 0.5, 0.5], ... % 灰色
            'sensor', [1, 0.5, 0], ...      % 橙色
            'warning', [1, 1, 0], ...       % 黄色
            'error', [1, 0, 0], ...         % 红色
            'info', [0, 0, 1] ...           % 蓝色
        );
        
        % 更新定时器
        updateTimer
        
        % 状态管理
        isActive = false
        selectedRobot = 1
        
        % 回调函数
        callbacks = struct(...
            'onRobotSelect', [], ...
            'onDataRequest', [], ...
            'onConfigChange', [] ...
        );
        
        % 性能监控
        guiPerformance = struct(...
            'updateTime', 0, ...
            'renderTime', 0, ...
            'memoryUsage', 0, ...
            'frameRate', 0 ...
        );
    end
    
    methods (Access = public)
        function obj = MonitorDisplayGUI(config)
            % 构造函数
            % 输入: config - 配置参数
            
            if nargin > 0 && isstruct(config)
                obj.displayConfig = obj.mergeStructs(obj.displayConfig, config);
            end
            
            obj.initializeGUI();
            obj.setupCallbacks();
            obj.initializeDataBuffers();
            
            fprintf('MonitorDisplayGUI initialized successfully\n');
        end
        
        function show(obj)
            % 显示监控界面
            
            if ishandle(obj.mainFigure)
                set(obj.mainFigure, 'Visible', 'on');
                figure(obj.mainFigure);
                
                if ~obj.isActive
                    obj.start();
                end
            end
        end
        
        function hide(obj)
            % 隐藏监控界面
            
            if ishandle(obj.mainFigure)
                set(obj.mainFigure, 'Visible', 'off');
            end
        end
        
        function start(obj)
            % 启动监控显示
            
            try
                obj.startUpdateTimer();
                obj.isActive = true;
                obj.logMessage('info', 'Monitor display started');
                
            catch ME
                obj.logMessage('error', ['Failed to start monitor: ' ME.message]);
            end
        end
        
        function stop(obj)
            % 停止监控显示
            
            try
                obj.stopUpdateTimer();
                obj.isActive = false;
                obj.logMessage('info', 'Monitor display stopped');
                
            catch ME
                obj.logMessage('error', ['Failed to stop monitor: ' ME.message]);
            end
        end
        
        function close(obj)
            % 关闭监控界面
            
            obj.stop();
            if ishandle(obj.mainFigure)
                delete(obj.mainFigure);
            end
        end
        
        function updateRobotData(obj, robotId, robotData)
            % 更新机器人数据
            % 输入: robotId - 机器人ID
            %       robotData - 机器人数据
            
            try
                % 添加到数据缓存
                obj.addToBuffer('robotStates', robotData);
                
                % 更新机器人状态表
                obj.updateRobotTable(robotId, robotData);
                
                % 更新位置和速度图
                obj.updateRobotCharts(robotId, robotData);
                
                % 更新电池状态
                obj.updateBatteryGauge(robotId, robotData);
                
            catch ME
                obj.logMessage('error', ['Failed to update robot data: ' ME.message]);
            end
        end
        
        function updatePerformanceData(obj, performanceData)
            % 更新性能数据
            % 输入: performanceData - 性能数据
            
            try
                % 添加到数据缓存
                obj.addToBuffer('performanceMetrics', performanceData);
                
                % 更新性能图表
                obj.updatePerformanceCharts(performanceData);
                
                % 更新性能表
                obj.updatePerformanceTable(performanceData);
                
            catch ME
                obj.logMessage('error', ['Failed to update performance data: ' ME.message]);
            end
        end
        
        function updateSensorData(obj, sensorData)
            % 更新传感器数据
            % 输入: sensorData - 传感器数据
            
            try
                % 添加到数据缓存
                obj.addToBuffer('sensorData', sensorData);
                
                % 更新传感器图表
                obj.updateSensorCharts(sensorData);
                
                % 更新传感器状态表
                obj.updateSensorTable(sensorData);
                
            catch ME
                obj.logMessage('error', ['Failed to update sensor data: ' ME.message]);
            end
        end
        
        function updatePathData(obj, pathData)
            % 更新路径数据
            % 输入: pathData - 路径数据
            
            try
                % 添加到数据缓存
                obj.addToBuffer('pathData', pathData);
                
                % 更新路径图
                obj.updatePathChart(pathData);
                
                % 更新算法状态
                obj.updateAlgorithmTable(pathData);
                
            catch ME
                obj.logMessage('error', ['Failed to update path data: ' ME.message]);
            end
        end
        
        function logMessage(obj, level, message)
            % 记录日志消息
            % 输入: level - 日志级别
            %       message - 消息内容
            
            try
                timestamp = datestr(now, 'HH:MM:SS.FFF');
                logEntry = struct(...
                    'timestamp', timestamp, ...
                    'level', level, ...
                    'message', message ...
                );
                
                % 添加到日志缓存
                obj.addToBuffer('logEntries', logEntry);
                
                % 更新日志显示
                obj.updateLogDisplay();
                
                % 输出到命令窗口
                fprintf('[%s] Monitor %s: %s\n', timestamp, upper(level), message);
                
            catch ME
                fprintf('Failed to log message: %s\n', ME.message);
            end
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
        
        function setConfiguration(obj, config)
            % 设置配置参数
            % 输入: config - 配置参数
            
            obj.displayConfig = obj.mergeStructs(obj.displayConfig, config);
            obj.applyConfiguration();
        end
        
        function config = getConfiguration(obj)
            % 获取配置参数
            % 输出: config - 配置参数
            
            config = obj.displayConfig;
        end
        
        function clearData(obj)
            % 清除所有数据
            
            obj.initializeDataBuffers();
            obj.clearAllCharts();
            obj.logMessage('info', 'All data cleared');
        end
        
        function exportData(obj, filename)
            % 导出数据
            % 输入: filename - 文件名
            
            try
                data = obj.dataBuffer;
                save(filename, 'data');
                obj.logMessage('info', ['Data exported to: ' filename]);
                
            catch ME
                obj.logMessage('error', ['Failed to export data: ' ME.message]);
            end
        end
    end
    
    methods (Access = private)
        function initializeGUI(obj)
            % 初始化GUI组件
            
            % 创建主窗口
            obj.mainFigure = figure(...
                'Name', 'ABU2026 System Monitor', ...
                'NumberTitle', 'off', ...
                'Position', [200, 100, 1000, 700], ...
                'MenuBar', 'none', ...
                'ToolBar', 'none', ...
                'Resize', 'on', ...
                'CloseRequestFcn', @obj.onCloseRequest);
            
            % 创建标签组
            obj.tabGroup = uitabgroup(obj.mainFigure, ...
                'Position', [0, 0, 1, 1]);
            
            % 创建各个标签页
            obj.createRobotStatusTab();
            obj.createSystemPerformanceTab();
            obj.createSensorDataTab();
            obj.createPathPlanningTab();
            obj.createLogTab();
        end
        
        function createRobotStatusTab(obj)
            % 创建机器人状态标签页
            
            obj.robotStatusTab = uitab(obj.tabGroup, 'Title', 'Robot Status');
            
            % 机器人状态表
            obj.robotTable = uitable(obj.robotStatusTab, ...
                'Position', [20, 500, 600, 150], ...
                'ColumnName', {'Robot ID', 'Position X', 'Position Y', 'Velocity', 'Status', 'Battery'}, ...
                'ColumnWidth', {80, 80, 80, 80, 100, 80}, ...
                'Data', {});
            
            % 机器人位置图
            obj.robotPositionAxes = axes('Parent', obj.robotStatusTab, ...
                'Position', [0.05, 0.55, 0.4, 0.4]);
            title(obj.robotPositionAxes, 'Robot Positions');
            xlabel(obj.robotPositionAxes, 'X (m)');
            ylabel(obj.robotPositionAxes, 'Y (m)');
            grid(obj.robotPositionAxes, 'on');
            
            % 机器人速度图
            obj.robotVelocityAxes = axes('Parent', obj.robotStatusTab, ...
                'Position', [0.55, 0.55, 0.4, 0.4]);
            title(obj.robotVelocityAxes, 'Robot Velocities');
            xlabel(obj.robotVelocityAxes, 'Time (s)');
            ylabel(obj.robotVelocityAxes, 'Velocity (m/s)');
            grid(obj.robotVelocityAxes, 'on');
            
            % 电池电量仪表 (简化为文本显示)
            obj.robotBatteryGauge = uicontrol(obj.robotStatusTab, ...
                'Style', 'text', ...
                'String', 'Battery: 100%', ...
                'Position', [650, 500, 150, 50], ...
                'FontSize', 12, ...
                'BackgroundColor', [0.9, 0.9, 0.9]);
        end
        
        function createSystemPerformanceTab(obj)
            % 创建系统性能标签页
            
            obj.systemPerformanceTab = uitab(obj.tabGroup, 'Title', 'System Performance');
            
            % CPU使用率图
            obj.cpuUsageAxes = axes('Parent', obj.systemPerformanceTab, ...
                'Position', [0.05, 0.55, 0.4, 0.4]);
            title(obj.cpuUsageAxes, 'CPU Usage');
            xlabel(obj.cpuUsageAxes, 'Time (s)');
            ylabel(obj.cpuUsageAxes, 'Usage (%)');
            ylim(obj.cpuUsageAxes, [0, 100]);
            grid(obj.cpuUsageAxes, 'on');
            
            % 内存使用率图
            obj.memoryUsageAxes = axes('Parent', obj.systemPerformanceTab, ...
                'Position', [0.55, 0.55, 0.4, 0.4]);
            title(obj.memoryUsageAxes, 'Memory Usage');
            xlabel(obj.memoryUsageAxes, 'Time (s)');
            ylabel(obj.memoryUsageAxes, 'Usage (%)');
            ylim(obj.memoryUsageAxes, [0, 100]);
            grid(obj.memoryUsageAxes, 'on');
            
            % 网络延迟图
            obj.networkLatencyAxes = axes('Parent', obj.systemPerformanceTab, ...
                'Position', [0.05, 0.05, 0.4, 0.4]);
            title(obj.networkLatencyAxes, 'Network Latency');
            xlabel(obj.networkLatencyAxes, 'Time (s)');
            ylabel(obj.networkLatencyAxes, 'Latency (ms)');
            grid(obj.networkLatencyAxes, 'on');
            
            % 性能指标表
            obj.performanceTable = uitable(obj.systemPerformanceTab, ...
                'Position', [550, 50, 400, 300], ...
                'ColumnName', {'Metric', 'Current', 'Average', 'Max'}, ...
                'ColumnWidth', {100, 80, 80, 80}, ...
                'Data', {});
        end
        
        function createSensorDataTab(obj)
            % 创建传感器数据标签页
            
            obj.sensorDataTab = uitab(obj.tabGroup, 'Title', 'Sensor Data');
            
            % 激光雷达数据图
            obj.lidarAxes = axes('Parent', obj.sensorDataTab, ...
                'Position', [0.05, 0.55, 0.4, 0.4]);
            title(obj.lidarAxes, 'LiDAR Data');
            xlabel(obj.lidarAxes, 'X (m)');
            ylabel(obj.lidarAxes, 'Y (m)');
            axis(obj.lidarAxes, 'equal');
            grid(obj.lidarAxes, 'on');
            
            % 摄像头数据图
            obj.cameraAxes = axes('Parent', obj.sensorDataTab, ...
                'Position', [0.55, 0.55, 0.4, 0.4]);
            title(obj.cameraAxes, 'Camera Data');
            
            % IMU数据图
            obj.imuAxes = axes('Parent', obj.sensorDataTab, ...
                'Position', [0.05, 0.05, 0.4, 0.4]);
            title(obj.imuAxes, 'IMU Data');
            xlabel(obj.imuAxes, 'Time (s)');
            ylabel(obj.imuAxes, 'Value');
            grid(obj.imuAxes, 'on');
            
            % 传感器状态表
            obj.sensorStatusTable = uitable(obj.sensorDataTab, ...
                'Position', [550, 50, 400, 300], ...
                'ColumnName', {'Sensor', 'Status', 'Data Rate', 'Last Update'}, ...
                'ColumnWidth', {100, 80, 80, 120}, ...
                'Data', {});
        end
        
        function createPathPlanningTab(obj)
            % 创建路径规划标签页
            
            obj.pathPlanningTab = uitab(obj.tabGroup, 'Title', 'Path Planning');
            
            % 路径显示图
            obj.pathAxes = axes('Parent', obj.pathPlanningTab, ...
                'Position', [0.05, 0.3, 0.6, 0.65]);
            title(obj.pathAxes, 'Path Planning');
            xlabel(obj.pathAxes, 'X (m)');
            ylabel(obj.pathAxes, 'Y (m)');
            axis(obj.pathAxes, 'equal');
            grid(obj.pathAxes, 'on');
            
            % 算法状态表
            obj.algorithmStatusTable = uitable(obj.pathPlanningTab, ...
                'Position', [700, 400, 280, 250], ...
                'ColumnName', {'Algorithm', 'Status', 'Time (ms)'}, ...
                'ColumnWidth', {100, 80, 100}, ...
                'Data', {});
            
            % 规划指标图
            obj.planningMetricsAxes = axes('Parent', obj.pathPlanningTab, ...
                'Position', [0.05, 0.05, 0.6, 0.2]);
            title(obj.planningMetricsAxes, 'Planning Metrics');
            xlabel(obj.planningMetricsAxes, 'Time (s)');
            ylabel(obj.planningMetricsAxes, 'Value');
            grid(obj.planningMetricsAxes, 'on');
        end
        
        function createLogTab(obj)
            % 创建日志标签页
            
            obj.logTab = uitab(obj.tabGroup, 'Title', 'Logs');
            
            % 日志过滤器
            uicontrol(obj.logTab, ...
                'Style', 'text', ...
                'String', 'Filter:', ...
                'Position', [20, 650, 50, 20]);
            
            obj.logFilterPopup = uicontrol(obj.logTab, ...
                'Style', 'popupmenu', ...
                'String', {'All', 'Info', 'Warning', 'Error'}, ...
                'Position', [80, 650, 100, 25], ...
                'Callback', @obj.onLogFilterChange);
            
            % 日志搜索框
            uicontrol(obj.logTab, ...
                'Style', 'text', ...
                'String', 'Search:', ...
                'Position', [200, 650, 50, 20]);
            
            obj.logSearchEdit = uicontrol(obj.logTab, ...
                'Style', 'edit', ...
                'Position', [260, 650, 200, 25], ...
                'Callback', @obj.onLogSearch);
            
            % 日志列表框
            obj.logListBox = uicontrol(obj.logTab, ...
                'Style', 'listbox', ...
                'Position', [20, 50, 940, 580], ...
                'FontName', 'Courier New', ...
                'FontSize', 9);
        end
        
        function setupCallbacks(obj)
            % 设置回调函数
            
            set(obj.mainFigure, 'CloseRequestFcn', @obj.onCloseRequest);
        end
        
        function initializeDataBuffers(obj)
            % 初始化数据缓存
            
            obj.dataBuffer.robotStates = [];
            obj.dataBuffer.performanceMetrics = [];
            obj.dataBuffer.sensorData = [];
            obj.dataBuffer.pathData = [];
            obj.dataBuffer.logEntries = {};
        end
        
        function startUpdateTimer(obj)
            % 启动更新定时器
            
            obj.updateTimer = timer(...
                'ExecutionMode', 'fixedRate', ...
                'Period', 1/obj.displayConfig.updateRate, ...
                'TimerFcn', @obj.onTimerUpdate);
            
            start(obj.updateTimer);
        end
        
        function stopUpdateTimer(obj)
            % 停止更新定时器
            
            if ~isempty(obj.updateTimer) && isvalid(obj.updateTimer)
                stop(obj.updateTimer);
                delete(obj.updateTimer);
                obj.updateTimer = [];
            end
        end
        
        function addToBuffer(obj, bufferName, data)
            % 添加数据到缓存
            
            if isfield(obj.dataBuffer, bufferName)
                buffer = obj.dataBuffer.(bufferName);
                
                % 添加时间戳
                if isstruct(data) && ~isfield(data, 'timestamp')
                    data.timestamp = now;
                end
                
                % 添加到缓存
                if iscell(buffer)
                    buffer{end+1} = data;
                else
                    buffer(end+1) = data;
                end
                
                % 限制缓存大小
                if length(buffer) > obj.displayConfig.bufferSize
                    if iscell(buffer)
                        buffer = buffer(2:end);
                    else
                        buffer = buffer(2:end);
                    end
                end
                
                obj.dataBuffer.(bufferName) = buffer;
            end
        end
        
        function updateRobotTable(obj, robotId, robotData)
            % 更新机器人状态表
            
            if ishandle(obj.robotTable)
                data = get(obj.robotTable, 'Data');
                
                % 确保表格有足够的行
                while size(data, 1) < robotId
                    data(end+1, :) = {robotId, 0, 0, 0, 'Unknown', 0};
                end
                
                % 更新数据
                if isfield(robotData, 'position')
                    data{robotId, 2} = robotData.position(1);
                    data{robotId, 3} = robotData.position(2);
                end
                
                if isfield(robotData, 'velocity')
                    data{robotId, 4} = norm(robotData.velocity);
                end
                
                if isfield(robotData, 'status')
                    data{robotId, 5} = robotData.status;
                end
                
                if isfield(robotData, 'battery')
                    data{robotId, 6} = robotData.battery;
                end
                
                set(obj.robotTable, 'Data', data);
            end
        end
        
        function updateRobotCharts(obj, robotId, robotData)
            % 更新机器人图表
            
            % 更新位置图
            if ishandle(obj.robotPositionAxes) && isfield(robotData, 'position')
                hold(obj.robotPositionAxes, 'on');
                color = obj.getColorForRobot(robotId);
                plot(obj.robotPositionAxes, robotData.position(1), robotData.position(2), ...
                    'o', 'Color', color, 'MarkerSize', obj.displayConfig.markerSize, ...
                    'MarkerFaceColor', color);
            end
            
            % 更新速度图 (简化实现)
            if ishandle(obj.robotVelocityAxes) && isfield(robotData, 'velocity')
                % 这里需要维护时间序列数据
                % 简化实现
            end
        end
        
        function updateBatteryGauge(obj, robotId, robotData)
            % 更新电池电量显示
            
            if ishandle(obj.robotBatteryGauge) && isfield(robotData, 'battery')
                batteryLevel = robotData.battery;
                batteryText = sprintf('Robot %d Battery: %.1f%%', robotId, batteryLevel);
                set(obj.robotBatteryGauge, 'String', batteryText);
                
                % 根据电量设置颜色
                if batteryLevel > 50
                    color = [0, 1, 0]; % 绿色
                elseif batteryLevel > 20
                    color = [1, 1, 0]; % 黄色
                else
                    color = [1, 0, 0]; % 红色
                end
                
                set(obj.robotBatteryGauge, 'BackgroundColor', color);
            end
        end
        
        function updatePerformanceCharts(obj, performanceData)
            % 更新性能图表
            
            % 简化实现 - 在实际应用中需要维护时间序列数据
            if isfield(performanceData, 'cpuUsage') && ishandle(obj.cpuUsageAxes)
                % 更新CPU使用率图
            end
            
            if isfield(performanceData, 'memoryUsage') && ishandle(obj.memoryUsageAxes)
                % 更新内存使用率图
            end
            
            if isfield(performanceData, 'networkLatency') && ishandle(obj.networkLatencyAxes)
                % 更新网络延迟图
            end
        end
        
        function updatePerformanceTable(obj, performanceData)
            % 更新性能表
            
            if ishandle(obj.performanceTable)
                % 简化实现
                data = {
                    'CPU Usage', sprintf('%.1f%%', performanceData.cpuUsage), '45.2%', '78.5%';
                    'Memory Usage', sprintf('%.1f%%', performanceData.memoryUsage), '32.1%', '65.3%';
                    'Network Latency', sprintf('%.1fms', performanceData.networkLatency), '12.5ms', '45.2ms'
                };
                
                set(obj.performanceTable, 'Data', data);
            end
        end
        
        function updateSensorCharts(obj, sensorData)
            % 更新传感器图表
            
            % 简化实现
        end
        
        function updateSensorTable(obj, sensorData)
            % 更新传感器状态表
            
            % 简化实现
        end
        
        function updatePathChart(obj, pathData)
            % 更新路径图
            
            % 简化实现
        end
        
        function updateAlgorithmTable(obj, pathData)
            % 更新算法状态表
            
            % 简化实现
        end
        
        function updateLogDisplay(obj)
            % 更新日志显示
            
            if ishandle(obj.logListBox)
                logEntries = obj.dataBuffer.logEntries;
                
                if ~isempty(logEntries)
                    % 格式化日志条目
                    logStrings = cell(length(logEntries), 1);
                    for i = 1:length(logEntries)
                        entry = logEntries{i};
                        logStrings{i} = sprintf('[%s] %s: %s', ...
                            entry.timestamp, upper(entry.level), entry.message);
                    end
                    
                    set(obj.logListBox, 'String', logStrings);
                    
                    % 滚动到底部
                    set(obj.logListBox, 'Value', length(logStrings));
                end
            end
        end
        
        function clearAllCharts(obj)
            % 清除所有图表
            
            axes_list = [obj.robotPositionAxes, obj.robotVelocityAxes, ...
                        obj.cpuUsageAxes, obj.memoryUsageAxes, obj.networkLatencyAxes, ...
                        obj.lidarAxes, obj.cameraAxes, obj.imuAxes, ...
                        obj.pathAxes, obj.planningMetricsAxes];
            
            for i = 1:length(axes_list)
                if ishandle(axes_list(i))
                    cla(axes_list(i));
                end
            end
        end
        
        function applyConfiguration(obj)
            % 应用配置
            
            % 更新定时器频率
            if obj.isActive
                obj.stopUpdateTimer();
                obj.startUpdateTimer();
            end
        end
        
        function color = getColorForRobot(obj, robotId)
            % 获取机器人颜色
            
            colorNames = fieldnames(obj.colorConfig);
            robotColors = colorNames(contains(colorNames, 'robot'));
            
            if robotId <= length(robotColors)
                color = obj.colorConfig.(robotColors{robotId});
            else
                % 默认颜色
                color = [0, 0, 0];
            end
        end
        
        function merged = mergeStructs(obj, struct1, struct2)
            % 合并结构体
            
            merged = struct1;
            fields = fieldnames(struct2);
            
            for i = 1:length(fields)
                merged.(fields{i}) = struct2.(fields{i});
            end
        end
        
        % 回调函数
        function onCloseRequest(obj, ~, ~)
            obj.close();
        end
        
        function onTimerUpdate(obj, ~, ~)
            % 定时器更新回调
            
            try
                % 更新GUI性能指标
                obj.updateGUIPerformance();
                
                % 触发数据请求回调
                if ~isempty(obj.callbacks.onDataRequest)
                    obj.callbacks.onDataRequest();
                end
                
            catch ME
                obj.logMessage('error', ['Timer update failed: ' ME.message]);
            end
        end
        
        function onLogFilterChange(obj, ~, ~)
            % 日志过滤器变化回调
            
            % 简化实现
        end
        
        function onLogSearch(obj, ~, ~)
            % 日志搜索回调
            
            % 简化实现
        end
        
        function updateGUIPerformance(obj)
            % 更新GUI性能指标
            
            % 简化实现
            obj.guiPerformance.updateTime = toc;
            obj.guiPerformance.frameRate = obj.displayConfig.updateRate;
        end
    end
end