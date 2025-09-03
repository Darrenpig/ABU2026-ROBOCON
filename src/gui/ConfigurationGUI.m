classdef ConfigurationGUI < handle
    % ConfigurationGUI - 配置管理图形用户界面
    % 用于ABU2026机器人路径规划系统的参数配置和设置管理
    % 支持算法参数、系统设置、机器人配置等功能
    
    properties (Access = private)
        % GUI组件
        mainFigure              % 主窗口
        tabGroup                % 标签组
        
        % 标签页
        algorithmTab            % 算法配置标签页
        robotTab                % 机器人配置标签页
        systemTab               % 系统配置标签页
        environmentTab          % 环境配置标签页
        advancedTab             % 高级配置标签页
        
        % 算法配置组件
        globalPlannerPanel      % 全局规划器面板
        localPlannerPanel       % 局部规划器面板
        coordinationPanel       % 协调策略面板
        globalPlannerPopup      % 全局规划器选择下拉框
        planningFrequencyEdit   % 规划频率编辑框
        maxPlanningTimeEdit     % 最大规划时间编辑框
        localPlannerPopup       % 局部规划器选择下拉框
        goalToleranceEdit       % 目标容差编辑框
        pathSmoothingCheckbox   % 路径平滑复选框
        coordinationStrategyPopup % 协调策略选择下拉框
        
        % 机器人配置组件
        robotListBox            % 机器人列表
        robotParamTable         % 机器人参数表
        robotAddButton          % 添加机器人按钮
        robotRemoveButton       % 删除机器人按钮
        
        % 系统配置组件
        systemParamTable        % 系统参数表
        loggingPanel            % 日志配置面板
        performancePanel        % 性能配置面板
        
        % 环境配置组件
        mapConfigPanel          % 地图配置面板
        obstaclePanel           % 障碍物配置面板
        sensorPanel             % 传感器配置面板
        
        % 高级配置组件
        expertModeCheckbox      % 专家模式复选框
        debugPanel              % 调试配置面板
        customParamTable        % 自定义参数表
        
        % 控制按钮
        saveButton              % 保存按钮
        loadButton              % 加载按钮
        resetButton             % 重置按钮
        applyButton             % 应用按钮
        cancelButton            % 取消按钮
        
        % 配置数据
        currentConfig = struct(...
            'algorithm', struct(), ...
            'robot', struct(), ...
            'system', struct(), ...
            'environment', struct(), ...
            'advanced', struct() ...
        );
        
        % 默认配置
        defaultConfig = struct(...
            'algorithm', struct(...
                'globalPlanner', 'AStar', ...
                'localPlanner', 'DWA', ...
                'coordinationStrategy', 'Centralized', ...
                'planningFrequency', 10, ...
                'maxPlanningTime', 0.1, ...
                'goalTolerance', 0.2, ...
                'pathSmoothingEnabled', true ...
            ), ...
            'robot', struct(...
                'maxVelocity', 1.0, ...
                'maxAcceleration', 0.5, ...
                'robotRadius', 0.3, ...
                'safetyDistance', 0.5, ...
                'communicationRange', 10.0, ...
                'batteryCapacity', 100.0 ...
            ), ...
            'system', struct(...
                'updateRate', 50, ...
                'logLevel', 'INFO', ...
                'maxLogSize', 1000, ...
                'enablePerformanceMonitoring', true, ...
                'memoryLimit', 512, ...
                'cpuLimit', 80 ...
            ), ...
            'environment', struct(...
                'mapResolution', 0.05, ...
                'mapSize', [20, 20], ...
                'obstacleInflation', 0.2, ...
                'sensorRange', 5.0, ...
                'sensorNoise', 0.01, ...
                'dynamicObstacles', false ...
            ), ...
            'advanced', struct(...
                'expertMode', false, ...
                'debugMode', false, ...
                'verboseLogging', false, ...
                'customParameters', struct() ...
            ) ...
        );
        
        % 配置验证规则
        validationRules = struct(...
            'algorithm', struct(...
                'planningFrequency', [1, 100], ...
                'maxPlanningTime', [0.01, 1.0], ...
                'goalTolerance', [0.01, 1.0] ...
            ), ...
            'robot', struct(...
                'maxVelocity', [0.1, 5.0], ...
                'maxAcceleration', [0.1, 2.0], ...
                'robotRadius', [0.1, 1.0], ...
                'safetyDistance', [0.1, 2.0] ...
            ), ...
            'system', struct(...
                'updateRate', [1, 1000], ...
                'maxLogSize', [100, 10000], ...
                'memoryLimit', [128, 2048], ...
                'cpuLimit', [10, 100] ...
            ), ...
            'environment', struct(...
                'mapResolution', [0.01, 0.5], ...
                'obstacleInflation', [0.0, 1.0], ...
                'sensorRange', [1.0, 20.0], ...
                'sensorNoise', [0.0, 0.1] ...
            ) ...
        );
        
        % 状态管理
        isModified = false
        expertMode = false
        
        % 回调函数
        callbacks = struct(...
            'onConfigChange', [], ...
            'onConfigSave', [], ...
            'onConfigLoad', [], ...
            'onConfigApply', [] ...
        );
    end
    
    methods (Access = public)
        function obj = ConfigurationGUI(config)
            % 构造函数
            % 输入: config - 初始配置参数
            
            if nargin > 0 && isstruct(config)
                obj.currentConfig = obj.mergeStructs(obj.defaultConfig, config);
            else
                obj.currentConfig = obj.defaultConfig;
            end
            
            obj.initializeGUI();
            obj.setupCallbacks();
            obj.loadConfiguration(obj.currentConfig);
            
            fprintf('ConfigurationGUI initialized successfully\n');
        end
        
        function show(obj)
            % 显示配置界面
            
            if ishandle(obj.mainFigure)
                set(obj.mainFigure, 'Visible', 'on');
                figure(obj.mainFigure);
            end
        end
        
        function hide(obj)
            % 隐藏配置界面
            
            if ishandle(obj.mainFigure)
                set(obj.mainFigure, 'Visible', 'off');
            end
        end
        
        function close(obj)
            % 关闭配置界面
            
            if obj.isModified
                choice = questdlg('Configuration has been modified. Save changes?', ...
                    'Unsaved Changes', 'Save', 'Discard', 'Cancel', 'Save');
                
                switch choice
                    case 'Save'
                        obj.saveConfiguration();
                    case 'Cancel'
                        return;
                end
            end
            
            if ishandle(obj.mainFigure)
                delete(obj.mainFigure);
            end
        end
        
        function loadConfiguration(obj, config)
            % 加载配置
            % 输入: config - 配置参数
            
            try
                if nargin < 2
                    % 从文件加载
                    [filename, pathname] = uigetfile('*.mat', 'Load Configuration');
                    if filename ~= 0
                        fullpath = fullfile(pathname, filename);
                        data = load(fullpath);
                        config = data.config;
                    else
                        return;
                    end
                end
                
                % 验证配置
                if obj.validateConfiguration(config)
                    obj.currentConfig = config;
                    obj.updateGUIFromConfig();
                    obj.isModified = false;
                    
                    % 触发回调
                    if ~isempty(obj.callbacks.onConfigLoad)
                        obj.callbacks.onConfigLoad(config);
                    end
                    
                    fprintf('Configuration loaded successfully\n');
                else
                    warndlg('Invalid configuration file', 'Load Error');
                end
                
            catch ME
                errordlg(['Failed to load configuration: ' ME.message], 'Load Error');
            end
        end
        
        function saveConfiguration(obj, filename)
            % 保存配置
            % 输入: filename - 文件名（可选）
            
            try
                if nargin < 2
                    % 选择保存文件
                    [filename, pathname] = uiputfile('*.mat', 'Save Configuration');
                    if filename ~= 0
                        filename = fullfile(pathname, filename);
                    else
                        return;
                    end
                end
                
                % 从GUI更新配置
                obj.updateConfigFromGUI();
                
                % 验证配置
                if obj.validateConfiguration(obj.currentConfig)
                    config = obj.currentConfig;
                    save(filename, 'config');
                    obj.isModified = false;
                    
                    % 触发回调
                    if ~isempty(obj.callbacks.onConfigSave)
                        obj.callbacks.onConfigSave(config, filename);
                    end
                    
                    fprintf('Configuration saved to: %s\n', filename);
                else
                    warndlg('Configuration validation failed', 'Save Error');
                end
                
            catch ME
                errordlg(['Failed to save configuration: ' ME.message], 'Save Error');
            end
        end
        
        function applyConfiguration(obj)
            % 应用配置
            
            try
                % 从GUI更新配置
                obj.updateConfigFromGUI();
                
                % 验证配置
                if obj.validateConfiguration(obj.currentConfig)
                    % 触发回调
                    if ~isempty(obj.callbacks.onConfigApply)
                        obj.callbacks.onConfigApply(obj.currentConfig);
                    end
                    
                    obj.isModified = false;
                    fprintf('Configuration applied successfully\n');
                else
                    warndlg('Configuration validation failed', 'Apply Error');
                end
                
            catch ME
                errordlg(['Failed to apply configuration: ' ME.message], 'Apply Error');
            end
        end
        
        function resetConfiguration(obj)
            % 重置配置到默认值
            
            choice = questdlg('Reset all settings to default values?', ...
                'Reset Configuration', 'Yes', 'No', 'No');
            
            if strcmp(choice, 'Yes')
                obj.currentConfig = obj.defaultConfig;
                obj.updateGUIFromConfig();
                obj.isModified = true;
                fprintf('Configuration reset to default values\n');
            end
        end
        
        function config = getCurrentConfiguration(obj)
            % 获取当前配置
            % 输出: config - 当前配置
            
            obj.updateConfigFromGUI();
            config = obj.currentConfig;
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
        
        function setExpertMode(obj, enabled)
            % 设置专家模式
            % 输入: enabled - 是否启用专家模式
            
            obj.expertMode = enabled;
            obj.updateExpertModeDisplay();
        end
        
        function enabled = isExpertModeEnabled(obj)
            % 检查是否启用专家模式
            % 输出: enabled - 是否启用专家模式
            
            enabled = obj.expertMode;
        end
        
        function valid = validateConfiguration(obj, config)
            % 验证配置
            % 输入: config - 配置参数
            % 输出: valid - 是否有效
            
            valid = true;
            
            try
                % 验证算法配置
                if isfield(config, 'algorithm')
                    valid = valid && obj.validateSection(config.algorithm, obj.validationRules.algorithm);
                end
                
                % 验证机器人配置
                if isfield(config, 'robot')
                    valid = valid && obj.validateSection(config.robot, obj.validationRules.robot);
                end
                
                % 验证系统配置
                if isfield(config, 'system')
                    valid = valid && obj.validateSection(config.system, obj.validationRules.system);
                end
                
                % 验证环境配置
                if isfield(config, 'environment')
                    valid = valid && obj.validateSection(config.environment, obj.validationRules.environment);
                end
                
            catch ME
                fprintf('Configuration validation error: %s\n', ME.message);
                valid = false;
            end
        end
    end
    
    methods (Access = private)
        function initializeGUI(obj)
            % 初始化GUI组件
            
            % 创建主窗口
            obj.mainFigure = figure(...
                'Name', 'ABU2026 System Configuration', ...
                'NumberTitle', 'off', ...
                'Position', [300, 150, 800, 600], ...
                'MenuBar', 'none', ...
                'ToolBar', 'none', ...
                'Resize', 'on', ...
                'CloseRequestFcn', @obj.onCloseRequest);
            
            % 创建标签组
            obj.tabGroup = uitabgroup(obj.mainFigure, ...
                'Position', [0.02, 0.15, 0.96, 0.8]);
            
            % 创建各个标签页
            obj.createAlgorithmTab();
            obj.createRobotTab();
            obj.createSystemTab();
            obj.createEnvironmentTab();
            obj.createAdvancedTab();
            
            % 创建控制按钮
            obj.createControlButtons();
        end
        
        function createAlgorithmTab(obj)
            % 创建算法配置标签页
            
            obj.algorithmTab = uitab(obj.tabGroup, 'Title', 'Algorithm');
            
            % 全局规划器面板
            obj.globalPlannerPanel = uipanel(obj.algorithmTab, ...
                'Title', 'Global Planner', ...
                'Position', [0.02, 0.7, 0.46, 0.28]);
            
            % 全局规划器选择
            uicontrol(obj.globalPlannerPanel, ...
                'Style', 'text', ...
                'String', 'Algorithm:', ...
                'Position', [10, 80, 80, 20], ...
                'HorizontalAlignment', 'left');
            
            obj.globalPlannerPopup = uicontrol(obj.globalPlannerPanel, ...
                'Style', 'popupmenu', ...
                'String', {'AStar', 'RRTStar', 'Dijkstra', 'PRM'}, ...
                'Position', [100, 80, 120, 25], ...
                'Callback', @obj.onConfigChange);
            
            % 规划频率
            uicontrol(obj.globalPlannerPanel, ...
                'Style', 'text', ...
                'String', 'Frequency (Hz):', ...
                'Position', [10, 50, 100, 20], ...
                'HorizontalAlignment', 'left');
            
            obj.planningFrequencyEdit = uicontrol(obj.globalPlannerPanel, ...
                'Style', 'edit', ...
                'Position', [120, 50, 60, 25], ...
                'Callback', @obj.onConfigChange);
            
            % 最大规划时间
            uicontrol(obj.globalPlannerPanel, ...
                'Style', 'text', ...
                'String', 'Max Time (s):', ...
                'Position', [10, 20, 100, 20], ...
                'HorizontalAlignment', 'left');
            
            obj.maxPlanningTimeEdit = uicontrol(obj.globalPlannerPanel, ...
                'Style', 'edit', ...
                'Position', [120, 20, 60, 25], ...
                'Callback', @obj.onConfigChange);
            
            % 局部规划器面板
            obj.localPlannerPanel = uipanel(obj.algorithmTab, ...
                'Title', 'Local Planner', ...
                'Position', [0.52, 0.7, 0.46, 0.28]);
            
            % 局部规划器选择
            uicontrol(obj.localPlannerPanel, ...
                'Style', 'text', ...
                'String', 'Algorithm:', ...
                'Position', [10, 80, 80, 20], ...
                'HorizontalAlignment', 'left');
            
            obj.localPlannerPopup = uicontrol(obj.localPlannerPanel, ...
                'Style', 'popupmenu', ...
                'String', {'DWA', 'TEB', 'VFH', 'APF'}, ...
                'Position', [100, 80, 120, 25], ...
                'Callback', @obj.onConfigChange);
            
            % 目标容差
            uicontrol(obj.localPlannerPanel, ...
                'Style', 'text', ...
                'String', 'Goal Tolerance (m):', ...
                'Position', [10, 50, 120, 20], ...
                'HorizontalAlignment', 'left');
            
            obj.goalToleranceEdit = uicontrol(obj.localPlannerPanel, ...
                'Style', 'edit', ...
                'Position', [140, 50, 60, 25], ...
                'Callback', @obj.onConfigChange);
            
            % 路径平滑
            obj.pathSmoothingCheckbox = uicontrol(obj.localPlannerPanel, ...
                'Style', 'checkbox', ...
                'String', 'Enable Path Smoothing', ...
                'Position', [10, 20, 150, 20], ...
                'Callback', @obj.onConfigChange);
            
            % 协调策略面板
            obj.coordinationPanel = uipanel(obj.algorithmTab, ...
                'Title', 'Coordination Strategy', ...
                'Position', [0.02, 0.4, 0.96, 0.28]);
            
            % 协调策略选择
            uicontrol(obj.coordinationPanel, ...
                'Style', 'text', ...
                'String', 'Strategy:', ...
                'Position', [10, 80, 80, 20], ...
                'HorizontalAlignment', 'left');
            
            obj.coordinationStrategyPopup = uicontrol(obj.coordinationPanel, ...
                'Style', 'popupmenu', ...
                'String', {'Centralized', 'Distributed', 'Hierarchical', 'Market-based'}, ...
                'Position', [100, 80, 150, 25], ...
                'Callback', @obj.onConfigChange);
        end
        
        function createRobotTab(obj)
            % 创建机器人配置标签页
            
            obj.robotTab = uitab(obj.tabGroup, 'Title', 'Robot');
            
            % 机器人列表
            uicontrol(obj.robotTab, ...
                'Style', 'text', ...
                'String', 'Robots:', ...
                'Position', [20, 520, 60, 20], ...
                'HorizontalAlignment', 'left');
            
            obj.robotListBox = uicontrol(obj.robotTab, ...
                'Style', 'listbox', ...
                'Position', [20, 400, 150, 120], ...
                'Callback', @obj.onRobotSelect);
            
            % 添加/删除机器人按钮
            obj.robotAddButton = uicontrol(obj.robotTab, ...
                'Style', 'pushbutton', ...
                'String', 'Add', ...
                'Position', [20, 370, 70, 25], ...
                'Callback', @obj.onAddRobot);
            
            obj.robotRemoveButton = uicontrol(obj.robotTab, ...
                'Style', 'pushbutton', ...
                'String', 'Remove', ...
                'Position', [100, 370, 70, 25], ...
                'Callback', @obj.onRemoveRobot);
            
            % 机器人参数表
            obj.robotParamTable = uitable(obj.robotTab, ...
                'Position', [200, 300, 550, 250], ...
                'ColumnName', {'Parameter', 'Value', 'Unit', 'Range'}, ...
                'ColumnWidth', {150, 100, 60, 120}, ...
                'ColumnEditable', [false, true, false, false], ...
                'CellEditCallback', @obj.onRobotParamEdit);
        end
        
        function createSystemTab(obj)
            % 创建系统配置标签页
            
            obj.systemTab = uitab(obj.tabGroup, 'Title', 'System');
            
            % 系统参数表
            obj.systemParamTable = uitable(obj.systemTab, ...
                'Position', [20, 300, 500, 250], ...
                'ColumnName', {'Parameter', 'Value', 'Unit', 'Description'}, ...
                'ColumnWidth', {120, 80, 60, 200}, ...
                'ColumnEditable', [false, true, false, false], ...
                'CellEditCallback', @obj.onSystemParamEdit);
            
            % 日志配置面板
            obj.loggingPanel = uipanel(obj.systemTab, ...
                'Title', 'Logging Configuration', ...
                'Position', [540, 400, 220, 150]);
            
            % 性能配置面板
            obj.performancePanel = uipanel(obj.systemTab, ...
                'Title', 'Performance Configuration', ...
                'Position', [540, 240, 220, 150]);
        end
        
        function createEnvironmentTab(obj)
            % 创建环境配置标签页
            
            obj.environmentTab = uitab(obj.tabGroup, 'Title', 'Environment');
            
            % 地图配置面板
            obj.mapConfigPanel = uipanel(obj.environmentTab, ...
                'Title', 'Map Configuration', ...
                'Position', [0.02, 0.7, 0.46, 0.28]);
            
            % 障碍物配置面板
            obj.obstaclePanel = uipanel(obj.environmentTab, ...
                'Title', 'Obstacle Configuration', ...
                'Position', [0.52, 0.7, 0.46, 0.28]);
            
            % 传感器配置面板
            obj.sensorPanel = uipanel(obj.environmentTab, ...
                'Title', 'Sensor Configuration', ...
                'Position', [0.02, 0.4, 0.96, 0.28]);
        end
        
        function createAdvancedTab(obj)
            % 创建高级配置标签页
            
            obj.advancedTab = uitab(obj.tabGroup, 'Title', 'Advanced');
            
            % 专家模式复选框
            obj.expertModeCheckbox = uicontrol(obj.advancedTab, ...
                'Style', 'checkbox', ...
                'String', 'Expert Mode', ...
                'Position', [20, 520, 100, 20], ...
                'Callback', @obj.onExpertModeChange);
            
            % 调试配置面板
            obj.debugPanel = uipanel(obj.advancedTab, ...
                'Title', 'Debug Configuration', ...
                'Position', [0.02, 0.6, 0.46, 0.35]);
            
            % 自定义参数表
            obj.customParamTable = uitable(obj.advancedTab, ...
                'Position', [400, 200, 350, 350], ...
                'ColumnName', {'Parameter', 'Value', 'Type'}, ...
                'ColumnWidth', {150, 100, 80}, ...
                'ColumnEditable', [true, true, true], ...
                'CellEditCallback', @obj.onCustomParamEdit);
        end
        
        function createControlButtons(obj)
            % 创建控制按钮
            
            buttonWidth = 80;
            buttonHeight = 30;
            buttonSpacing = 10;
            startX = 50;
            buttonY = 20;
            
            obj.loadButton = uicontrol(obj.mainFigure, ...
                'Style', 'pushbutton', ...
                'String', 'Load', ...
                'Position', [startX, buttonY, buttonWidth, buttonHeight], ...
                'Callback', @obj.onLoadConfig);
            
            obj.saveButton = uicontrol(obj.mainFigure, ...
                'Style', 'pushbutton', ...
                'String', 'Save', ...
                'Position', [startX + buttonWidth + buttonSpacing, buttonY, buttonWidth, buttonHeight], ...
                'Callback', @obj.onSaveConfig);
            
            obj.resetButton = uicontrol(obj.mainFigure, ...
                'Style', 'pushbutton', ...
                'String', 'Reset', ...
                'Position', [startX + 2*(buttonWidth + buttonSpacing), buttonY, buttonWidth, buttonHeight], ...
                'Callback', @obj.onResetConfig);
            
            obj.applyButton = uicontrol(obj.mainFigure, ...
                'Style', 'pushbutton', ...
                'String', 'Apply', ...
                'Position', [startX + 3*(buttonWidth + buttonSpacing), buttonY, buttonWidth, buttonHeight], ...
                'Callback', @obj.onApplyConfig);
            
            obj.cancelButton = uicontrol(obj.mainFigure, ...
                'Style', 'pushbutton', ...
                'String', 'Cancel', ...
                'Position', [startX + 4*(buttonWidth + buttonSpacing), buttonY, buttonWidth, buttonHeight], ...
                'Callback', @obj.onCancelConfig);
        end
        
        function setupCallbacks(obj)
            % 设置回调函数
            
            set(obj.mainFigure, 'CloseRequestFcn', @obj.onCloseRequest);
        end
        
        function updateGUIFromConfig(obj)
            % 从配置更新GUI
            
            try
                % 更新算法配置
                if isfield(obj.currentConfig, 'algorithm')
                    alg = obj.currentConfig.algorithm;
                    
                    if isfield(alg, 'globalPlanner')
                        obj.setPopupValue(obj.globalPlannerPopup, alg.globalPlanner);
                    end
                    
                    if isfield(alg, 'localPlanner')
                        obj.setPopupValue(obj.localPlannerPopup, alg.localPlanner);
                    end
                    
                    if isfield(alg, 'coordinationStrategy')
                        obj.setPopupValue(obj.coordinationStrategyPopup, alg.coordinationStrategy);
                    end
                    
                    if isfield(alg, 'planningFrequency')
                        set(obj.planningFrequencyEdit, 'String', num2str(alg.planningFrequency));
                    end
                    
                    if isfield(alg, 'maxPlanningTime')
                        set(obj.maxPlanningTimeEdit, 'String', num2str(alg.maxPlanningTime));
                    end
                    
                    if isfield(alg, 'goalTolerance')
                        set(obj.goalToleranceEdit, 'String', num2str(alg.goalTolerance));
                    end
                    
                    if isfield(alg, 'pathSmoothingEnabled')
                        set(obj.pathSmoothingCheckbox, 'Value', alg.pathSmoothingEnabled);
                    end
                end
                
                % 更新高级配置
                if isfield(obj.currentConfig, 'advanced')
                    adv = obj.currentConfig.advanced;
                    
                    if isfield(adv, 'expertMode')
                        set(obj.expertModeCheckbox, 'Value', adv.expertMode);
                        obj.expertMode = adv.expertMode;
                        obj.updateExpertModeDisplay();
                    end
                end
                
                % 更新其他配置...
                
            catch ME
                fprintf('Error updating GUI from config: %s\n', ME.message);
            end
        end
        
        function updateConfigFromGUI(obj)
            % 从GUI更新配置
            
            try
                % 更新算法配置
                obj.currentConfig.algorithm.globalPlanner = obj.getPopupValue(obj.globalPlannerPopup);
                obj.currentConfig.algorithm.localPlanner = obj.getPopupValue(obj.localPlannerPopup);
                obj.currentConfig.algorithm.coordinationStrategy = obj.getPopupValue(obj.coordinationStrategyPopup);
                obj.currentConfig.algorithm.planningFrequency = str2double(get(obj.planningFrequencyEdit, 'String'));
                obj.currentConfig.algorithm.maxPlanningTime = str2double(get(obj.maxPlanningTimeEdit, 'String'));
                obj.currentConfig.algorithm.goalTolerance = str2double(get(obj.goalToleranceEdit, 'String'));
                obj.currentConfig.algorithm.pathSmoothingEnabled = get(obj.pathSmoothingCheckbox, 'Value');
                
                % 更新高级配置
                obj.currentConfig.advanced.expertMode = get(obj.expertModeCheckbox, 'Value');
                
                % 更新其他配置...
                
            catch ME
                fprintf('Error updating config from GUI: %s\n', ME.message);
            end
        end
        
        function updateExpertModeDisplay(obj)
            % 更新专家模式显示
            
            % 根据专家模式显示/隐藏高级选项
            if obj.expertMode
                set(obj.advancedTab, 'Parent', obj.tabGroup);
            else
                % 简化实现 - 在实际应用中可能需要隐藏某些控件
            end
        end
        
        function valid = validateSection(obj, section, rules)
            % 验证配置段
            
            valid = true;
            fields = fieldnames(rules);
            
            for i = 1:length(fields)
                field = fields{i};
                if isfield(section, field)
                    value = section.(field);
                    rule = rules.(field);
                    
                    if isnumeric(rule) && length(rule) == 2
                        % 数值范围验证
                        if value < rule(1) || value > rule(2)
                            fprintf('Validation failed for %s: value %g not in range [%g, %g]\n', ...
                                field, value, rule(1), rule(2));
                            valid = false;
                        end
                    end
                end
            end
        end
        
        function setPopupValue(obj, popup, value)
            % 设置下拉菜单值
            
            strings = get(popup, 'String');
            idx = find(strcmp(strings, value));
            if ~isempty(idx)
                set(popup, 'Value', idx(1));
            end
        end
        
        function value = getPopupValue(obj, popup)
            % 获取下拉菜单值
            
            strings = get(popup, 'String');
            idx = get(popup, 'Value');
            value = strings{idx};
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
        
        % 回调函数
        function onCloseRequest(obj, ~, ~)
            obj.close();
        end
        
        function onConfigChange(obj, ~, ~)
            obj.isModified = true;
            
            if ~isempty(obj.callbacks.onConfigChange)
                obj.callbacks.onConfigChange();
            end
        end
        
        function onRobotSelect(obj, ~, ~)
            % 机器人选择回调
            % 简化实现
        end
        
        function onAddRobot(obj, ~, ~)
            % 添加机器人回调
            % 简化实现
            obj.isModified = true;
        end
        
        function onRemoveRobot(obj, ~, ~)
            % 删除机器人回调
            % 简化实现
            obj.isModified = true;
        end
        
        function onRobotParamEdit(obj, ~, ~)
            % 机器人参数编辑回调
            obj.isModified = true;
        end
        
        function onSystemParamEdit(obj, ~, ~)
            % 系统参数编辑回调
            obj.isModified = true;
        end
        
        function onCustomParamEdit(obj, ~, ~)
            % 自定义参数编辑回调
            obj.isModified = true;
        end
        
        function onExpertModeChange(obj, ~, ~)
            % 专家模式变化回调
            obj.expertMode = get(obj.expertModeCheckbox, 'Value');
            obj.updateExpertModeDisplay();
            obj.isModified = true;
        end
        
        function onLoadConfig(obj, ~, ~)
            obj.loadConfiguration();
        end
        
        function onSaveConfig(obj, ~, ~)
            obj.saveConfiguration();
        end
        
        function onResetConfig(obj, ~, ~)
            obj.resetConfiguration();
        end
        
        function onApplyConfig(obj, ~, ~)
            obj.applyConfiguration();
        end
        
        function onCancelConfig(obj, ~, ~)
            obj.close();
        end
    end
end