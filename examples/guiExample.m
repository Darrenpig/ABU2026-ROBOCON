function guiExample()
% GUIEXAMPLE ABU2026 GUI系统使用示例
% 
% 功能说明：
%   演示ABU2026路径规划系统GUI界面的使用方法，包括：
%   - 主界面启动和配置
%   - 遥控界面操作
%   - 监控界面显示
%   - 配置界面设置
%   - 系统状态监控
%
% 作者: ABU2026开发团队
% 日期: 2024年

    fprintf('=== ABU2026 GUI系统使用示例 ===\n\n');
    
    % 1. 启动主GUI界面
    fprintf('1. 启动主GUI界面...\n');
    mainGUI = startMainGUI();
    
    % 2. 演示遥控界面
    fprintf('\n2. 演示遥控界面...\n');
    demonstrateRemoteControl(mainGUI);
    
    % 3. 演示监控界面
    fprintf('\n3. 演示监控界面...\n');
    demonstrateMonitorDisplay(mainGUI);
    
    % 4. 演示配置界面
    fprintf('\n4. 演示配置界面...\n');
    demonstrateConfiguration(mainGUI);
    
    % 5. 演示系统状态监控
    fprintf('\n5. 演示系统状态监控...\n');
    demonstrateStatusMonitoring(mainGUI);
    
    % 6. 演示GUI工具功能
    fprintf('\n6. 演示GUI工具功能...\n');
    demonstrateGUIUtils();
    
    % 7. 清理和关闭
    fprintf('\n7. 清理和关闭GUI...\n');
    cleanupGUI(mainGUI);
    
    fprintf('\n=== GUI系统示例完成 ===\n');
end

function mainGUI = startMainGUI()
% 启动主GUI界面
    try
        % 创建主GUI
        mainGUI = MainGUI();
        
        % 配置主界面
        config = struct();
        config.title = 'ABU2026路径规划系统';
        config.size = [1200, 800];
        config.position = [100, 100];
        config.theme = 'modern';
        
        mainGUI.setConfiguration(config);
        
        % 显示主界面
        mainGUI.show();
        
        fprintf('   主GUI界面启动成功\n');
        fprintf('   窗口尺寸: %d x %d\n', config.size(1), config.size(2));
        fprintf('   主题: %s\n', config.theme);
        
        % 等待界面初始化
        pause(1);
        
    catch ME
        fprintf('   主GUI启动失败: %s\n', ME.message);
        mainGUI = [];
    end
end

function demonstrateRemoteControl(mainGUI)
% 演示遥控界面功能
    fprintf('   启动遥控界面...\n');
    
    try
        % 获取遥控界面
        remoteControl = mainGUI.getRemoteControlInterface();
        
        if isempty(remoteControl)
            % 创建遥控界面
            remoteControl = RemoteControlInterface();
            mainGUI.addModule('remote_control', remoteControl);
        end
        
        % 配置遥控界面
        remoteConfig = struct();
        remoteConfig.controlMode = 'joystick';
        remoteConfig.maxSpeed = 3.0;
        remoteConfig.maxAngularSpeed = 2.0;
        remoteConfig.deadZone = 0.1;
        remoteConfig.responseTime = 0.05;
        
        remoteControl.setConfiguration(remoteConfig);
        
        % 模拟连接机器人
        fprintf('   连接机器人...\n');
        robotId = 'demo_robot';
        connectionSuccess = remoteControl.connectRobot(robotId);
        
        if connectionSuccess
            fprintf('   机器人连接成功: %s\n', robotId);
            
            % 模拟遥控操作
            fprintf('   模拟遥控操作...\n');
            simulateRemoteOperations(remoteControl, robotId);
            
        else
            fprintf('   机器人连接失败\n');
        end
        
    catch ME
        fprintf('   遥控界面演示失败: %s\n', ME.message);
    end
end

function simulateRemoteOperations(remoteControl, robotId)
% 模拟遥控操作
    operations = {
        struct('type', 'move_forward', 'value', 1.0, 'duration', 2.0);
        struct('type', 'turn_left', 'value', 0.5, 'duration', 1.0);
        struct('type', 'move_forward', 'value', 0.8, 'duration', 1.5);
        struct('type', 'turn_right', 'value', 0.3, 'duration', 0.8);
        struct('type', 'stop', 'value', 0, 'duration', 0.5);
    };
    
    for i = 1:length(operations)
        op = operations{i};
        
        fprintf('     执行操作: %s (值=%.1f, 持续%.1f秒)\n', ...
                op.type, op.value, op.duration);
        
        % 发送控制命令
        command = struct();
        command.type = op.type;
        command.value = op.value;
        command.robotId = robotId;
        
        success = remoteControl.sendCommand(command);
        
        if success
            fprintf('     命令发送成功\n');
        else
            fprintf('     命令发送失败\n');
        end
        
        % 模拟操作持续时间
        pause(op.duration);
        
        % 获取机器人状态
        status = remoteControl.getRobotStatus(robotId);
        if ~isempty(status)
            fprintf('     机器人状态: 位置=(%.2f,%.2f), 速度=%.2f\n', ...
                    status.position(1), status.position(2), status.speed);
        end
    end
end

function demonstrateMonitorDisplay(mainGUI)
% 演示监控界面功能
    fprintf('   启动监控界面...\n');
    
    try
        % 获取监控界面
        monitorDisplay = mainGUI.getMonitorDisplayGUI();
        
        if isempty(monitorDisplay)
            % 创建监控界面
            monitorDisplay = MonitorDisplayGUI();
            mainGUI.addModule('monitor_display', monitorDisplay);
        end
        
        % 配置监控界面
        monitorConfig = struct();
        monitorConfig.updateFrequency = 10; % 10Hz更新频率
        monitorConfig.historyLength = 100;  % 保存100个历史数据点
        monitorConfig.displayMode = 'realtime';
        monitorConfig.chartTypes = {'line', 'bar', 'scatter'};
        
        monitorDisplay.setConfiguration(monitorConfig);
        
        % 模拟数据更新
        fprintf('   模拟实时数据更新...\n');
        simulateDataUpdates(monitorDisplay);
        
    catch ME
        fprintf('   监控界面演示失败: %s\n', ME.message);
    end
end

function simulateDataUpdates(monitorDisplay)
% 模拟数据更新
    fprintf('     开始数据模拟 (持续10秒)...\n');
    
    startTime = tic;
    updateCount = 0;
    
    while toc(startTime) < 10 % 运行10秒
        updateCount = updateCount + 1;
        
        % 生成模拟数据
        timestamp = now;
        
        % 机器人状态数据
        robotData = struct();
        robotData.timestamp = timestamp;
        robotData.robotId = 'demo_robot';
        robotData.position = [5 + sin(updateCount * 0.1) * 3, 5 + cos(updateCount * 0.1) * 3, updateCount * 0.05];
        robotData.velocity = [cos(updateCount * 0.1), -sin(updateCount * 0.1), 0.05];
        robotData.battery = max(20, 100 - updateCount * 0.5);
        robotData.status = 'active';
        
        % 系统性能数据
        systemData = struct();
        systemData.timestamp = timestamp;
        systemData.cpuUsage = 30 + 20 * sin(updateCount * 0.2);
        systemData.memoryUsage = 40 + 15 * cos(updateCount * 0.15);
        systemData.networkLatency = 10 + 5 * rand();
        systemData.taskCount = max(0, round(10 + 5 * sin(updateCount * 0.1)));
        
        % 传感器数据
        sensorData = struct();
        sensorData.timestamp = timestamp;
        sensorData.lidarPoints = 1000 + round(200 * rand());
        sensorData.cameraFPS = 25 + round(5 * rand());
        sensorData.imuAccel = [rand() - 0.5, rand() - 0.5, 9.8 + (rand() - 0.5) * 0.2];
        sensorData.temperature = 25 + 10 * sin(updateCount * 0.05);
        
        % 更新监控界面
        monitorDisplay.updateRobotData(robotData);
        monitorDisplay.updateSystemData(systemData);
        monitorDisplay.updateSensorData(sensorData);
        
        % 每秒输出一次状态
        if mod(updateCount, 10) == 0
            fprintf('     更新 %d: CPU=%.1f%%, 内存=%.1f%%, 电池=%.1f%%\n', ...
                    updateCount, systemData.cpuUsage, systemData.memoryUsage, robotData.battery);
        end
        
        pause(0.1); % 100ms更新间隔
    end
    
    fprintf('     数据模拟完成，共更新 %d 次\n', updateCount);
end

function demonstrateConfiguration(mainGUI)
% 演示配置界面功能
    fprintf('   启动配置界面...\n');
    
    try
        % 获取配置界面
        configGUI = mainGUI.getConfigurationGUI();
        
        if isempty(configGUI)
            % 创建配置界面
            configGUI = ConfigurationGUI();
            mainGUI.addModule('configuration', configGUI);
        end
        
        % 显示配置界面
        configGUI.show();
        
        % 演示配置操作
        fprintf('   演示配置操作...\n');
        demonstrateConfigOperations(configGUI);
        
    catch ME
        fprintf('   配置界面演示失败: %s\n', ME.message);
    end
end

function demonstrateConfigOperations(configGUI)
% 演示配置操作
    % 1. 加载默认配置
    fprintf('     加载默认配置...\n');
    defaultConfig = createDefaultConfiguration();
    configGUI.loadConfiguration(defaultConfig);
    
    % 2. 修改算法参数
    fprintf('     修改算法参数...\n');
    algorithmConfig = struct();
    algorithmConfig.globalPlanner = 'A*';
    algorithmConfig.localPlanner = 'DWA';
    algorithmConfig.heuristicWeight = 1.5;
    algorithmConfig.maxSpeed = 2.5;
    algorithmConfig.safetyDistance = 0.8;
    
    configGUI.updateAlgorithmConfig(algorithmConfig);
    
    % 3. 配置机器人参数
    fprintf('     配置机器人参数...\n');
    robotConfig = struct();
    robotConfig.robotId = 'config_robot';
    robotConfig.type = 'autonomous';
    robotConfig.maxSpeed = 3.0;
    robotConfig.radius = 0.25;
    robotConfig.capabilities = {'navigation', 'manipulation'};
    
    configGUI.addRobotConfig(robotConfig);
    
    % 4. 系统设置
    fprintf('     修改系统设置...\n');
    systemConfig = struct();
    systemConfig.logLevel = 'INFO';
    systemConfig.updateFrequency = 20;
    systemConfig.communicationTimeout = 5.0;
    systemConfig.enableDebugMode = true;
    
    configGUI.updateSystemConfig(systemConfig);
    
    % 5. 验证配置
    fprintf('     验证配置...\n');
    currentConfig = configGUI.getCurrentConfiguration();
    isValid = configGUI.validateConfiguration(currentConfig);
    
    if isValid
        fprintf('     配置验证成功\n');
    else
        fprintf('     配置验证失败\n');
    end
    
    % 6. 保存配置
    fprintf('     保存配置...\n');
    configFile = 'demo_config.mat';
    success = configGUI.saveConfiguration(configFile);
    
    if success
        fprintf('     配置保存成功: %s\n', configFile);
    else
        fprintf('     配置保存失败\n');
    end
end

function config = createDefaultConfiguration()
% 创建默认配置
    config = struct();
    
    % 算法配置
    config.algorithm = struct();
    config.algorithm.globalPlanner = 'A*';
    config.algorithm.localPlanner = 'DWA';
    config.algorithm.heuristicWeight = 1.0;
    config.algorithm.maxIterations = 10000;
    
    % 机器人配置
    config.robots = {};
    robot1 = struct();
    robot1.id = 'robot1';
    robot1.type = 'autonomous';
    robot1.maxSpeed = 2.0;
    robot1.radius = 0.3;
    config.robots{end+1} = robot1;
    
    % 系统配置
    config.system = struct();
    config.system.logLevel = 'INFO';
    config.system.updateFrequency = 10;
    config.system.enableGUI = true;
    
    % 环境配置
    config.environment = struct();
    config.environment.mapSize = [20, 15];
    config.environment.resolution = 0.1;
    config.environment.safetyMargin = 0.5;
end

function demonstrateStatusMonitoring(mainGUI)
% 演示系统状态监控
    fprintf('   启动系统状态监控...\n');
    
    try
        % 创建状态监控器
        statusMonitor = SystemStatusMonitor();
        
        % 配置监控器
        monitorConfig = struct();
        monitorConfig.updateInterval = 1.0; % 1秒更新间隔
        monitorConfig.historyLength = 60;   % 保存60秒历史
        monitorConfig.enableAlerts = true;
        monitorConfig.alertThresholds = struct();
        monitorConfig.alertThresholds.cpuUsage = 80;
        monitorConfig.alertThresholds.memoryUsage = 85;
        monitorConfig.alertThresholds.diskUsage = 90;
        
        statusMonitor.setConfiguration(monitorConfig);
        
        % 启动监控
        statusMonitor.startMonitoring();
        fprintf('   状态监控已启动\n');
        
        % 运行监控演示
        fprintf('   运行监控演示 (15秒)...\n');
        runMonitoringDemo(statusMonitor);
        
        % 停止监控
        statusMonitor.stopMonitoring();
        fprintf('   状态监控已停止\n');
        
        % 显示监控统计
        displayMonitoringStats(statusMonitor);
        
    catch ME
        fprintf('   状态监控演示失败: %s\n', ME.message);
    end
end

function runMonitoringDemo(statusMonitor)
% 运行监控演示
    startTime = tic;
    
    while toc(startTime) < 15 % 运行15秒
        % 获取系统状态
        systemStatus = statusMonitor.getSystemStatus();
        appStatus = statusMonitor.getApplicationStatus();
        
        % 每5秒输出一次状态
        elapsed = toc(startTime);
        if mod(round(elapsed), 5) == 0 && mod(round(elapsed * 10), 10) == 0
            fprintf('     [%.0fs] CPU: %.1f%%, 内存: %.1f%%, 活跃机器人: %d\n', ...
                    elapsed, systemStatus.cpuUsage, systemStatus.memoryUsage, appStatus.activeRobots);
        end
        
        % 检查报警
        alerts = statusMonitor.getActiveAlerts();
        if ~isempty(alerts)
            for i = 1:length(alerts)
                alert = alerts{i};
                fprintf('     ⚠️  报警: %s - %s\n', alert.type, alert.message);
            end
        end
        
        pause(0.5);
    end
end

function displayMonitoringStats(statusMonitor)
% 显示监控统计
    fprintf('   监控统计信息:\n');
    
    stats = statusMonitor.getStatistics();
    
    fprintf('     监控时长: %.1f 秒\n', stats.monitoringDuration);
    fprintf('     数据点数: %d\n', stats.dataPoints);
    fprintf('     平均CPU使用率: %.1f%%\n', stats.averageCpuUsage);
    fprintf('     平均内存使用率: %.1f%%\n', stats.averageMemoryUsage);
    fprintf('     峰值CPU使用率: %.1f%%\n', stats.peakCpuUsage);
    fprintf('     峰值内存使用率: %.1f%%\n', stats.peakMemoryUsage);
    fprintf('     报警次数: %d\n', stats.alertCount);
end

function demonstrateGUIUtils()
% 演示GUI工具功能
    fprintf('   演示GUI工具功能...\n');
    
    try
        % 颜色管理
        fprintf('     测试颜色管理...\n');
        primaryColor = GUIUtils.getPrimaryColor();
        successColor = GUIUtils.getSuccessColor();
        warningColor = GUIUtils.getWarningColor();
        errorColor = GUIUtils.getErrorColor();
        
        fprintf('       主色调: RGB(%.0f,%.0f,%.0f)\n', primaryColor(1)*255, primaryColor(2)*255, primaryColor(3)*255);
        fprintf('       成功色: RGB(%.0f,%.0f,%.0f)\n', successColor(1)*255, successColor(2)*255, successColor(3)*255);
        
        % 数据格式化
        fprintf('     测试数据格式化...\n');
        testValue = 1234.5678;
        formattedNumber = GUIUtils.formatNumber(testValue, 2);
        formattedPercent = GUIUtils.formatPercentage(0.8567);
        formattedTime = GUIUtils.formatTime(3661); % 1小时1分1秒
        formattedSize = GUIUtils.formatFileSize(1048576); % 1MB
        
        fprintf('       数值格式化: %.4f -> %s\n', testValue, formattedNumber);
        fprintf('       百分比格式化: 0.8567 -> %s\n', formattedPercent);
        fprintf('       时间格式化: 3661秒 -> %s\n', formattedTime);
        fprintf('       文件大小格式化: 1048576字节 -> %s\n', formattedSize);
        
        % 布局辅助
        fprintf('     测试布局辅助...\n');
        containerSize = [800, 600];
        componentSize = [200, 150];
        centerPos = GUIUtils.getCenterPosition(containerSize, componentSize);
        
        fprintf('       居中位置计算: 容器(%dx%d) 组件(%dx%d) -> 位置(%.0f,%.0f)\n', ...
                containerSize(1), containerSize(2), componentSize(1), componentSize(2), ...
                centerPos(1), centerPos(2));
        
        % 网格布局
        gridSize = [3, 2]; % 3列2行
        cellSize = GUIUtils.calculateGridCellSize(containerSize, gridSize, [10, 10]);
        fprintf('       网格单元尺寸: %dx%d网格 -> 单元(%.0fx%.0f)\n', ...
                gridSize(1), gridSize(2), cellSize(1), cellSize(2));
        
        fprintf('     GUI工具功能测试完成\n');
        
    catch ME
        fprintf('     GUI工具演示失败: %s\n', ME.message);
    end
end

function cleanupGUI(mainGUI)
% 清理和关闭GUI
    try
        if ~isempty(mainGUI)
            % 保存当前配置
            fprintf('   保存当前配置...\n');
            mainGUI.saveCurrentState();
            
            % 关闭所有模块
            fprintf('   关闭所有模块...\n');
            modules = mainGUI.getModules();
            for i = 1:length(modules)
                module = modules{i};
                if ~isempty(module) && isvalid(module)
                    module.close();
                end
            end
            
            % 关闭主界面
            fprintf('   关闭主界面...\n');
            mainGUI.close();
            
            fprintf('   GUI清理完成\n');
        end
        
    catch ME
        fprintf('   GUI清理过程中发生错误: %s\n', ME.message);
    end
    
    % 清理工作空间
    fprintf('   清理工作空间...\n');
    clear mainGUI;
end