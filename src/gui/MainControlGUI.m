classdef MainControlGUI < handle
    % MainControlGUI - 主控制图形用户界面
    % 用于ABU2026机器人路径规划系统的用户控制界面
    % 支持遥控、监控和配置功能
    
    properties (Access = public)
        isRunning               % 运行状态标志
    end
    
    properties (Access = private)
        % GUI组件
        mainFigure              % 主窗口
        menuBar                 % 菜单栏
        toolBar                 % 工具栏
        statusBar               % 状态栏
        
        % 面板组件
        controlPanel            % 控制面板
        monitorPanel            % 监控面板
        configPanel             % 配置面板
        mapPanel                % 地图显示面板
        
        % 控制组件
        remoteControlGroup      % 遥控控制组
        autoControlGroup        % 自动控制组
        emergencyStopButton     % 紧急停止按钮
        
        % 监控组件
        robotStatusTable        % 机器人状态表
        performanceAxes         % 性能监控图表
        logTextArea             % 日志文本区域
        
        % 配置组件
        parameterTable          % 参数配置表
        algorithmSelector       % 算法选择器
        saveConfigButton        % 保存配置按钮
        loadConfigButton        % 加载配置按钮
        
        % 地图显示组件
        mapAxes                 % 地图显示坐标轴
        robotMarkers            % 机器人标记
        pathLines               % 路径线条
        obstaclePatches         % 障碍物补丁
        
        % 数据和状态
        robotControllers        % 机器人控制器
        systemConfig            % 系统配置
        guiState                % GUI状态
        updateTimer             % 更新定时器
        
        % 回调函数
        callbacks = struct(...
            'onRobotCommand', [], ...
            'onConfigChange', [], ...
            'onEmergencyStop', [], ...
            'onMapUpdate', [] ...
        );
        
        % GUI配置
        guiConfig = struct(...
            'windowSize', [1200, 800], ...
            'updateRate', 10, ...           % Hz
            'maxLogLines', 1000, ...
            'defaultColors', struct(...
                'robot1', [1, 0, 0], ...    % 红色
                'robot2', [0, 0, 1], ...    % 蓝色
                'path', [0, 1, 0], ...      % 绿色
                'obstacle', [0.5, 0.5, 0.5] ... % 灰色
            ), ...
            'iconSize', 20, ...
            'fontSize', 10 ...
        );
    end
    
    methods (Access = public)
        function obj = MainControlGUI(robotControllers, config)
            % 构造函数
            % 输入: robotControllers - 机器人控制器数组
            %       config - 配置参数
            
            if nargin > 0
                obj.robotControllers = robotControllers;
            end
            
            if nargin > 1 && isstruct(config)
                obj.systemConfig = config;
            else
                obj.systemConfig = obj.getDefaultConfig();
            end
            
            obj.initializeGUI();
            obj.setupCallbacks();
            obj.startUpdateTimer();
            
            % 初始化GUI状态
            obj.guiState.isRunning = true;
            
            fprintf('MainControlGUI initialized successfully\n');
        end
        
        function show(obj)
            % 显示GUI
            if ishandle(obj.mainFigure)
                set(obj.mainFigure, 'Visible', 'on');
                figure(obj.mainFigure);
            end
        end
        
        function hide(obj)
            % 隐藏GUI
            if ishandle(obj.mainFigure)
                set(obj.mainFigure, 'Visible', 'off');
            end
        end
        
        function close(obj)
            % 关闭GUI
            obj.guiState.isRunning = false;
            obj.stopUpdateTimer();
            if ishandle(obj.mainFigure)
                delete(obj.mainFigure);
            end
        end
        
        function running = getIsRunning(obj)
            % 获取运行状态
            running = obj.guiState.isRunning;
        end
        
        function updateRobotStatus(obj, robotId, status)
            % 更新机器人状态显示
            % 输入: robotId - 机器人ID
            %       status - 状态信息
            
            try
                if ishandle(obj.robotStatusTable)
                    % 更新状态表
                    data = get(obj.robotStatusTable, 'Data');
                    if robotId <= size(data, 1)
                        data{robotId, 2} = status.position;
                        data{robotId, 3} = status.velocity;
                        data{robotId, 4} = status.status;
                        data{robotId, 5} = status.controlMode;
                        set(obj.robotStatusTable, 'Data', data);
                    end
                end
                
                % 更新地图上的机器人位置
                obj.updateRobotMarker(robotId, status.position);
                
            catch ME
                obj.logMessage('error', ['Failed to update robot status: ' ME.message]);
            end
        end
        
        function updateMap(obj, mapData)
            % 更新地图显示
            % 输入: mapData - 地图数据
            
            try
                if ishandle(obj.mapAxes)
                    % 清除旧的地图数据
                    cla(obj.mapAxes);
                    
                    % 显示占用栅格
                    if isfield(mapData, 'occupancyGrid')
                        imagesc(obj.mapAxes, mapData.occupancyGrid);
                        colormap(obj.mapAxes, 'gray');
                    end
                    
                    % 显示障碍物
                    if isfield(mapData, 'obstacles')
                        obj.drawObstacles(mapData.obstacles);
                    end
                    
                    % 显示路径
                    if isfield(mapData, 'paths')
                        obj.drawPaths(mapData.paths);
                    end
                    
                    % 重新绘制机器人标记
                    obj.redrawRobotMarkers();
                    
                    axis(obj.mapAxes, 'equal');
                    grid(obj.mapAxes, 'on');
                end
                
            catch ME
                obj.logMessage('error', ['Failed to update map: ' ME.message]);
            end
        end
        
        function updatePerformanceMetrics(obj, metrics)
            % 更新性能指标显示
            % 输入: metrics - 性能指标数据
            
            try
                if ishandle(obj.performanceAxes)
                    % 清除旧数据
                    cla(obj.performanceAxes);
                    
                    % 绘制性能曲线
                    if isfield(metrics, 'processingTime')
                        plot(obj.performanceAxes, metrics.processingTime, 'b-', 'LineWidth', 2);
                        hold(obj.performanceAxes, 'on');
                    end
                    
                    if isfield(metrics, 'memoryUsage')
                        plot(obj.performanceAxes, metrics.memoryUsage, 'r--', 'LineWidth', 2);
                    end
                    
                    if isfield(metrics, 'cpuUsage')
                        plot(obj.performanceAxes, metrics.cpuUsage, 'g:', 'LineWidth', 2);
                    end
                    
                    legend(obj.performanceAxes, {'Processing Time', 'Memory Usage', 'CPU Usage'});
                    xlabel(obj.performanceAxes, 'Time');
                    ylabel(obj.performanceAxes, 'Value');
                    title(obj.performanceAxes, 'System Performance');
                    grid(obj.performanceAxes, 'on');
                end
                
            catch ME
                obj.logMessage('error', ['Failed to update performance metrics: ' ME.message]);
            end
        end
        
        function logMessage(obj, level, message)
            % 记录日志消息
            % 输入: level - 日志级别 ('info', 'warning', 'error')
            %       message - 消息内容
            
            try
                timestamp = datestr(now, 'HH:MM:SS');
                logEntry = sprintf('[%s] %s: %s', timestamp, upper(level), message);
                
                if ishandle(obj.logTextArea)
                    % 获取当前文本
                    currentText = get(obj.logTextArea, 'String');
                    
                    % 添加新日志
                    if ischar(currentText)
                        newText = {currentText; logEntry};
                    else
                        newText = [currentText; {logEntry}];
                    end
                    
                    % 限制日志行数
                    if length(newText) > obj.guiConfig.maxLogLines
                        newText = newText((end-obj.guiConfig.maxLogLines+1):end);
                    end
                    
                    set(obj.logTextArea, 'String', newText);
                    
                    % 滚动到底部
                    set(obj.logTextArea, 'Value', length(newText));
                end
                
                % 同时输出到命令窗口
                fprintf('%s\n', logEntry);
                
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
        
        function config = getConfiguration(obj)
            % 获取当前配置
            % 输出: config - 配置参数
            
            config = obj.systemConfig;
        end
        
        function setConfiguration(obj, config)
            % 设置配置参数
            % 输入: config - 配置参数
            
            obj.systemConfig = config;
            obj.updateConfigurationDisplay();
        end
    end
    
    methods (Access = private)
        function initializeGUI(obj)
            % 初始化GUI组件
            
            % 创建主窗口
            obj.mainFigure = figure(...
                'Name', 'ABU2026 Robot Control System', ...
                'NumberTitle', 'off', ...
                'Position', [100, 100, obj.guiConfig.windowSize], ...
                'MenuBar', 'none', ...
                'ToolBar', 'none', ...
                'Resize', 'on', ...
                'CloseRequestFcn', @obj.onCloseRequest);
            
            % 创建菜单栏
            obj.createMenuBar();
            
            % 创建工具栏
            obj.createToolBar();
            
            % 创建主要面板
            obj.createMainPanels();
            
            % 创建控制面板
            obj.createControlPanel();
            
            % 创建监控面板
            obj.createMonitorPanel();
            
            % 创建配置面板
            obj.createConfigPanel();
            
            % 创建地图面板
            obj.createMapPanel();
            
            % 创建状态栏
            obj.createStatusBar();
            
            % 初始化GUI状态
            obj.guiState = struct(...
                'isRunning', false, ...
                'selectedRobot', 1, ...
                'currentMode', 'manual', ...
                'emergencyStop', false ...
            );
        end
        
        function createMenuBar(obj)
            % 创建菜单栏
            
            obj.menuBar = uimenu(obj.mainFigure, 'Label', 'File');
            uimenu(obj.menuBar, 'Label', 'New Configuration', 'Callback', @obj.onNewConfig);
            uimenu(obj.menuBar, 'Label', 'Load Configuration', 'Callback', @obj.onLoadConfig);
            uimenu(obj.menuBar, 'Label', 'Save Configuration', 'Callback', @obj.onSaveConfig);
            uimenu(obj.menuBar, 'Label', 'Exit', 'Callback', @obj.onExit, 'Separator', 'on');
            
            viewMenu = uimenu(obj.mainFigure, 'Label', 'View');
            uimenu(viewMenu, 'Label', 'Control Panel', 'Callback', @obj.onToggleControlPanel);
            uimenu(viewMenu, 'Label', 'Monitor Panel', 'Callback', @obj.onToggleMonitorPanel);
            uimenu(viewMenu, 'Label', 'Config Panel', 'Callback', @obj.onToggleConfigPanel);
            
            helpMenu = uimenu(obj.mainFigure, 'Label', 'Help');
            uimenu(helpMenu, 'Label', 'About', 'Callback', @obj.onAbout);
        end
        
        function createToolBar(obj)
            % 创建工具栏
            
            % 简化实现，使用按钮代替工具栏
            obj.toolBar = uipanel(obj.mainFigure, ...
                'Position', [0, 0.95, 1, 0.05], ...
                'BorderType', 'line');
            
            % 添加工具按钮
            uicontrol(obj.toolBar, ...
                'Style', 'pushbutton', ...
                'String', 'Start', ...
                'Position', [10, 5, 60, 25], ...
                'Callback', @obj.onStartSystem);
            
            uicontrol(obj.toolBar, ...
                'Style', 'pushbutton', ...
                'String', 'Stop', ...
                'Position', [80, 5, 60, 25], ...
                'Callback', @obj.onStopSystem);
            
            obj.emergencyStopButton = uicontrol(obj.toolBar, ...
                'Style', 'pushbutton', ...
                'String', 'EMERGENCY STOP', ...
                'Position', [150, 5, 120, 25], ...
                'BackgroundColor', [1, 0, 0], ...
                'ForegroundColor', [1, 1, 1], ...
                'FontWeight', 'bold', ...
                'Callback', @obj.onEmergencyStop);
        end
        
        function createMainPanels(obj)
            % 创建主要面板布局
            
            % 控制面板 (左上)
            obj.controlPanel = uipanel(obj.mainFigure, ...
                'Title', 'Robot Control', ...
                'Position', [0.01, 0.51, 0.48, 0.43]);
            
            % 监控面板 (右上)
            obj.monitorPanel = uipanel(obj.mainFigure, ...
                'Title', 'System Monitor', ...
                'Position', [0.51, 0.51, 0.48, 0.43]);
            
            % 地图面板 (左下)
            obj.mapPanel = uipanel(obj.mainFigure, ...
                'Title', 'Environment Map', ...
                'Position', [0.01, 0.06, 0.48, 0.43]);
            
            % 配置面板 (右下)
            obj.configPanel = uipanel(obj.mainFigure, ...
                'Title', 'Configuration', ...
                'Position', [0.51, 0.06, 0.48, 0.43]);
        end
        
        function createControlPanel(obj)
            % 创建控制面板
            
            % 遥控控制组
            obj.remoteControlGroup = uibuttongroup(obj.controlPanel, ...
                'Title', 'Remote Control', ...
                'Position', [0.05, 0.6, 0.9, 0.35]);
            
            % 方向控制按钮
            uicontrol(obj.remoteControlGroup, ...
                'Style', 'pushbutton', ...
                'String', '↑', ...
                'Position', [100, 80, 40, 30], ...
                'Callback', @(src,evt)obj.onDirectionCommand('forward'));
            
            uicontrol(obj.remoteControlGroup, ...
                'Style', 'pushbutton', ...
                'String', '←', ...
                'Position', [50, 50, 40, 30], ...
                'Callback', @(src,evt)obj.onDirectionCommand('left'));
            
            uicontrol(obj.remoteControlGroup, ...
                'Style', 'pushbutton', ...
                'String', '→', ...
                'Position', [150, 50, 40, 30], ...
                'Callback', @(src,evt)obj.onDirectionCommand('right'));
            
            uicontrol(obj.remoteControlGroup, ...
                'Style', 'pushbutton', ...
                'String', '↓', ...
                'Position', [100, 20, 40, 30], ...
                'Callback', @(src,evt)obj.onDirectionCommand('backward'));
            
            % 自动控制组
            obj.autoControlGroup = uibuttongroup(obj.controlPanel, ...
                'Title', 'Automatic Control', ...
                'Position', [0.05, 0.2, 0.9, 0.35]);
            
            uicontrol(obj.autoControlGroup, ...
                'Style', 'pushbutton', ...
                'String', 'Start Auto', ...
                'Position', [20, 60, 80, 30], ...
                'Callback', @obj.onStartAuto);
            
            uicontrol(obj.autoControlGroup, ...
                'Style', 'pushbutton', ...
                'String', 'Stop Auto', ...
                'Position', [120, 60, 80, 30], ...
                'Callback', @obj.onStopAuto);
            
            uicontrol(obj.autoControlGroup, ...
                'Style', 'pushbutton', ...
                'String', 'Set Goal', ...
                'Position', [220, 60, 80, 30], ...
                'Callback', @obj.onSetGoal);
        end
        
        function createMonitorPanel(obj)
            % 创建监控面板
            
            % 机器人状态表
            obj.robotStatusTable = uitable(obj.monitorPanel, ...
                'Position', [20, 200, 400, 150], ...
                'ColumnName', {'Robot ID', 'Position', 'Velocity', 'Status', 'Mode'}, ...
                'ColumnWidth', {60, 100, 80, 80, 80}, ...
                'Data', {1, '[0,0,0]', '[0,0,0]', 'Idle', 'Manual'; ...
                         2, '[0,0,0]', '[0,0,0]', 'Idle', 'Auto'});
            
            % 性能监控图表
            obj.performanceAxes = axes('Parent', obj.monitorPanel, ...
                'Position', [0.1, 0.1, 0.8, 0.4]);
            
            title(obj.performanceAxes, 'System Performance');
            xlabel(obj.performanceAxes, 'Time');
            ylabel(obj.performanceAxes, 'Value');
            grid(obj.performanceAxes, 'on');
        end
        
        function createConfigPanel(obj)
            % 创建配置面板
            
            % 参数配置表
            obj.parameterTable = uitable(obj.configPanel, ...
                'Position', [20, 200, 400, 150], ...
                'ColumnName', {'Parameter', 'Value'}, ...
                'ColumnWidth', {200, 200}, ...
                'ColumnEditable', [false, true], ...
                'Data', {'Max Speed', '1.0'; 'Max Acceleration', '0.5'; 'Planning Frequency', '10'});
            
            % 算法选择器
            uicontrol(obj.configPanel, ...
                'Style', 'text', ...
                'String', 'Path Planning Algorithm:', ...
                'Position', [20, 160, 150, 20], ...
                'HorizontalAlignment', 'left');
            
            obj.algorithmSelector = uicontrol(obj.configPanel, ...
                'Style', 'popupmenu', ...
                'String', {'A*', 'RRT*', 'Dijkstra', 'DWA', 'TEB'}, ...
                'Position', [180, 160, 100, 25]);
            
            % 配置按钮
            obj.saveConfigButton = uicontrol(obj.configPanel, ...
                'Style', 'pushbutton', ...
                'String', 'Save Config', ...
                'Position', [20, 20, 100, 30], ...
                'Callback', @obj.onSaveConfig);
            
            obj.loadConfigButton = uicontrol(obj.configPanel, ...
                'Style', 'pushbutton', ...
                'String', 'Load Config', ...
                'Position', [140, 20, 100, 30], ...
                'Callback', @obj.onLoadConfig);
        end
        
        function createMapPanel(obj)
            % 创建地图面板
            
            obj.mapAxes = axes('Parent', obj.mapPanel, ...
                'Position', [0.1, 0.1, 0.8, 0.8]);
            
            title(obj.mapAxes, 'Environment Map');
            xlabel(obj.mapAxes, 'X (m)');
            ylabel(obj.mapAxes, 'Y (m)');
            axis(obj.mapAxes, 'equal');
            grid(obj.mapAxes, 'on');
            
            % 初始化标记
            obj.robotMarkers = [];
            obj.pathLines = [];
            obj.obstaclePatches = [];
        end
        
        function createStatusBar(obj)
            % 创建状态栏
            
            obj.statusBar = uicontrol(obj.mainFigure, ...
                'Style', 'text', ...
                'String', 'Ready', ...
                'Position', [0, 0, obj.guiConfig.windowSize(1), 20], ...
                'HorizontalAlignment', 'left', ...
                'BackgroundColor', [0.9, 0.9, 0.9]);
        end
        
        function setupCallbacks(obj)
            % 设置回调函数
            
            % 窗口关闭回调
            set(obj.mainFigure, 'CloseRequestFcn', @obj.onCloseRequest);
            
            % 地图点击回调
            set(obj.mapAxes, 'ButtonDownFcn', @obj.onMapClick);
        end
        
        function startUpdateTimer(obj)
            % 启动更新定时器
            
            obj.updateTimer = timer(...
                'ExecutionMode', 'fixedRate', ...
                'Period', 1/obj.guiConfig.updateRate, ...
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
        
        function config = getDefaultConfig(obj)
            % 获取默认配置
            
            config = struct(...
                'maxSpeed', 1.0, ...
                'maxAcceleration', 0.5, ...
                'planningFrequency', 10, ...
                'algorithm', 'A*', ...
                'safetyDistance', 0.3 ...
            );
        end
        
        % 回调函数实现
        function onCloseRequest(obj, ~, ~)
            obj.close();
        end
        
        function onTimerUpdate(obj, ~, ~)
            % 定时器更新回调
            try
                % 更新状态栏
                statusText = sprintf('System Running - Time: %s', datestr(now, 'HH:MM:SS'));
                set(obj.statusBar, 'String', statusText);
                
                % 触发其他更新
                if ~isempty(obj.callbacks.onMapUpdate)
                    obj.callbacks.onMapUpdate();
                end
            catch ME
                obj.logMessage('error', ['Timer update failed: ' ME.message]);
            end
        end
        
        function onDirectionCommand(obj, direction)
            % 方向控制回调
            obj.logMessage('info', ['Direction command: ' direction]);
            
            if ~isempty(obj.callbacks.onRobotCommand)
                obj.callbacks.onRobotCommand(obj.guiState.selectedRobot, direction);
            end
        end
        
        function onStartAuto(obj, ~, ~)
            obj.logMessage('info', 'Starting automatic mode');
            obj.guiState.currentMode = 'auto';
        end
        
        function onStopAuto(obj, ~, ~)
            obj.logMessage('info', 'Stopping automatic mode');
            obj.guiState.currentMode = 'manual';
        end
        
        function onSetGoal(obj, ~, ~)
            obj.logMessage('info', 'Click on map to set goal position');
        end
        
        function onEmergencyStop(obj, ~, ~)
            obj.logMessage('warning', 'EMERGENCY STOP ACTIVATED');
            obj.guiState.emergencyStop = true;
            
            if ~isempty(obj.callbacks.onEmergencyStop)
                obj.callbacks.onEmergencyStop();
            end
        end
        
        function onStartSystem(obj, ~, ~)
            obj.logMessage('info', 'System started');
            obj.guiState.isRunning = true;
        end
        
        function onStopSystem(obj, ~, ~)
            obj.logMessage('info', 'System stopped');
            obj.guiState.isRunning = false;
        end
        
        function onMapClick(obj, ~, ~)
            % 地图点击回调
            point = get(obj.mapAxes, 'CurrentPoint');
            x = point(1,1);
            y = point(1,2);
            
            obj.logMessage('info', sprintf('Map clicked at (%.2f, %.2f)', x, y));
        end
        
        function onNewConfig(obj, ~, ~)
            obj.systemConfig = obj.getDefaultConfig();
            obj.updateConfigurationDisplay();
            obj.logMessage('info', 'New configuration created');
        end
        
        function onLoadConfig(obj, ~, ~)
            [filename, pathname] = uigetfile('*.mat', 'Load Configuration');
            if filename ~= 0
                try
                    data = load(fullfile(pathname, filename));
                    obj.systemConfig = data.config;
                    obj.updateConfigurationDisplay();
                    obj.logMessage('info', ['Configuration loaded: ' filename]);
                catch ME
                    obj.logMessage('error', ['Failed to load configuration: ' ME.message]);
                end
            end
        end
        
        function onSaveConfig(obj, ~, ~)
            [filename, pathname] = uiputfile('*.mat', 'Save Configuration');
            if filename ~= 0
                try
                    config = obj.systemConfig; %#ok<NASGU>
                    save(fullfile(pathname, filename), 'config');
                    obj.logMessage('info', ['Configuration saved: ' filename]);
                catch ME
                    obj.logMessage('error', ['Failed to save configuration: ' ME.message]);
                end
            end
        end
        
        function onToggleControlPanel(obj, ~, ~)
            % 切换控制面板显示
            if strcmp(get(obj.controlPanel, 'Visible'), 'on')
                set(obj.controlPanel, 'Visible', 'off');
            else
                set(obj.controlPanel, 'Visible', 'on');
            end
        end
        
        function onToggleMonitorPanel(obj, ~, ~)
            % 切换监控面板显示
            if strcmp(get(obj.monitorPanel, 'Visible'), 'on')
                set(obj.monitorPanel, 'Visible', 'off');
            else
                set(obj.monitorPanel, 'Visible', 'on');
            end
        end
        
        function onToggleConfigPanel(obj, ~, ~)
            % 切换配置面板显示
            if strcmp(get(obj.configPanel, 'Visible'), 'on')
                set(obj.configPanel, 'Visible', 'off');
            else
                set(obj.configPanel, 'Visible', 'on');
            end
        end
        
        function onAbout(obj, ~, ~)
            msgbox('ABU2026 Robot Path Planning System v1.0', 'About', 'help');
        end
        
        function onExit(obj, ~, ~)
            obj.close();
        end
        
        % 辅助方法
        function updateRobotMarker(obj, robotId, position)
            % 更新机器人标记位置
            try
                if robotId <= length(obj.robotMarkers) && ishandle(obj.robotMarkers(robotId))
                    set(obj.robotMarkers(robotId), 'XData', position(1), 'YData', position(2));
                else
                    % 创建新标记
                    hold(obj.mapAxes, 'on');
                    color = obj.guiConfig.defaultColors.(['robot' num2str(robotId)]);
                    obj.robotMarkers(robotId) = plot(obj.mapAxes, position(1), position(2), ...
                        'o', 'MarkerSize', obj.guiConfig.iconSize, ...
                        'MarkerFaceColor', color, 'MarkerEdgeColor', 'k');
                end
            catch ME
                obj.logMessage('error', ['Failed to update robot marker: ' ME.message]);
            end
        end
        
        function redrawRobotMarkers(obj)
            % 重新绘制所有机器人标记
            % 简化实现
        end
        
        function drawObstacles(obj, obstacles)
            % 绘制障碍物
            % 简化实现
        end
        
        function drawPaths(obj, paths)
            % 绘制路径
            % 简化实现
        end
        
        function updateConfigurationDisplay(obj)
            % 更新配置显示
            try
                if ishandle(obj.parameterTable)
                    % 更新参数表
                    data = get(obj.parameterTable, 'Data');
                    fields = fieldnames(obj.systemConfig);
                    for i = 1:min(length(fields), size(data, 1))
                        data{i, 2} = num2str(obj.systemConfig.(fields{i}));
                    end
                    set(obj.parameterTable, 'Data', data);
                end
            catch ME
                obj.logMessage('error', ['Failed to update configuration display: ' ME.message]);
            end
        end
    end
end