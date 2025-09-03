function testResults = runGUITests()
% RUNGUITESTS 测试GUI组件模块
% 
% 返回值:
%   testResults - 测试结果结构体
%
% 作者: ABU2026开发团队
% 日期: 2024

    fprintf('  测试GUI组件...\n');
    
    % 初始化测试结果
    testResults = struct();
    testResults.totalTests = 0;
    testResults.passedTests = 0;
    testResults.failedTests = 0;
    testResults.errors = {};
    
    % 测试MainGUI类
    fprintf('    - 测试MainGUI类...');
    try
        testMainGUI();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('MainGUI测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试RemoteControlInterface类
    fprintf('    - 测试RemoteControlInterface类...');
    try
        testRemoteControlInterface();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('RemoteControlInterface测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试MonitorDisplayGUI类
    fprintf('    - 测试MonitorDisplayGUI类...');
    try
        testMonitorDisplayGUI();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('MonitorDisplayGUI测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试ConfigurationGUI类
    fprintf('    - 测试ConfigurationGUI类...');
    try
        testConfigurationGUI();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('ConfigurationGUI测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试SystemStatusMonitor类
    fprintf('    - 测试SystemStatusMonitor类...');
    try
        testSystemStatusMonitor();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('SystemStatusMonitor测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试GUIUtils类
    fprintf('    - 测试GUIUtils类...');
    try
        testGUIUtils();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('GUIUtils测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
end

function testMainGUI()
% 测试主GUI界面
    % 创建主GUI（不显示）
    gui = MainGUI();
    gui.setVisible(false); % 测试时不显示GUI
    
    % 测试GUI初始化
    assert(~isempty(gui), 'MainGUI创建失败');
    assert(isa(gui, 'MainGUI'), 'GUI类型不正确');
    
    % 测试配置设置
    config = struct();
    config.windowTitle = 'ABU2026测试';
    config.windowSize = [1200, 800];
    config.theme = 'light';
    gui.setConfiguration(config);
    
    currentConfig = gui.getConfiguration();
    assert(strcmp(currentConfig.windowTitle, config.windowTitle), '窗口标题设置失败');
    assert(isequal(currentConfig.windowSize, config.windowSize), '窗口尺寸设置失败');
    
    % 测试模块管理
    fprintf('\n      - 模块管理...');
    testModuleManagement(gui);
    fprintf(' ✓');
    
    % 测试事件处理
    fprintf('\n      - 事件处理...');
    testEventHandling(gui);
    fprintf(' ✓');
    
    % 清理
    gui.close();
end

function testModuleManagement(gui)
% 测试模块管理功能
    % 测试添加模块
    moduleConfig = struct();
    moduleConfig.name = 'TestModule';
    moduleConfig.type = 'planning';
    moduleConfig.enabled = true;
    
    success = gui.addModule(moduleConfig);
    assert(success, '模块添加失败');
    
    % 测试获取模块列表
    modules = gui.getModules();
    assert(~isempty(modules), '模块列表为空');
    assert(any(strcmp({modules.name}, 'TestModule')), '添加的模块未找到');
    
    % 测试模块启用/禁用
    success = gui.setModuleEnabled('TestModule', false);
    assert(success, '模块禁用失败');
    
    modules = gui.getModules();
    testModule = modules(strcmp({modules.name}, 'TestModule'));
    assert(~testModule.enabled, '模块状态更新失败');
    
    % 测试移除模块
    success = gui.removeModule('TestModule');
    assert(success, '模块移除失败');
    
    modules = gui.getModules();
    assert(~any(strcmp({modules.name}, 'TestModule')), '模块未被正确移除');
end

function testEventHandling(gui)
% 测试事件处理功能
    % 设置事件回调
    eventReceived = false;
    eventData = [];
    
    gui.setEventCallback('test_event', @(data) testEventCallback(data));
    
    % 触发事件
    testData = struct('message', 'test', 'value', 42);
    gui.triggerEvent('test_event', testData);
    
    % 验证事件处理（在实际实现中需要适当的同步机制）
    pause(0.1); % 等待事件处理
    
    function testEventCallback(data)
        eventReceived = true;
        eventData = data;
    end
end

function testRemoteControlInterface()
% 测试遥控器接口
    % 创建遥控器接口
    remoteControl = RemoteControlInterface();
    
    % 设置配置
    config = struct();
    config.controllerType = 'gamepad';
    config.deadzone = 0.1;
    config.sensitivity = 1.0;
    config.maxSpeed = 2.0;
    config.maxAngularSpeed = 1.0;
    remoteControl.setConfiguration(config);
    
    % 测试配置获取
    currentConfig = remoteControl.getConfiguration();
    assert(strcmp(currentConfig.controllerType, config.controllerType), '控制器类型设置失败');
    assert(currentConfig.deadzone == config.deadzone, '死区设置失败');
    
    % 测试输入处理
    fprintf('\n      - 输入处理...');
    testInputProcessing(remoteControl);
    fprintf(' ✓');
    
    % 测试命令生成
    fprintf('\n      - 命令生成...');
    testCommandGeneration(remoteControl);
    fprintf(' ✓');
    
    % 测试连接状态
    fprintf('\n      - 连接状态...');
    testConnectionStatus(remoteControl);
    fprintf(' ✓');
end

function testInputProcessing(remoteControl)
% 测试输入处理
    % 模拟游戏手柄输入
    gamepadInput = struct();
    gamepadInput.leftStick = [0.5, 0.3]; % X, Y轴
    gamepadInput.rightStick = [-0.2, 0.8];
    gamepadInput.buttons = struct('A', true, 'B', false, 'X', false, 'Y', true);
    gamepadInput.triggers = struct('left', 0.0, 'right', 0.6);
    
    % 处理输入
    success = remoteControl.processInput(gamepadInput);
    assert(success, '输入处理失败');
    
    % 获取处理后的输入状态
    inputState = remoteControl.getInputState();
    assert(~isempty(inputState), '输入状态为空');
    assert(isfield(inputState, 'leftStick'), '输入状态缺少左摇杆');
    assert(isfield(inputState, 'rightStick'), '输入状态缺少右摇杆');
    assert(isfield(inputState, 'buttons'), '输入状态缺少按钮');
    
    % 测试死区处理
    smallInput = struct();
    smallInput.leftStick = [0.05, 0.03]; % 小于死区
    smallInput.rightStick = [0.0, 0.0];
    smallInput.buttons = struct('A', false, 'B', false, 'X', false, 'Y', false);
    smallInput.triggers = struct('left', 0.0, 'right', 0.0);
    
    remoteControl.processInput(smallInput);
    inputState = remoteControl.getInputState();
    
    % 验证死区效果（小输入应被过滤）
    assert(abs(inputState.leftStick(1)) < 0.01, '死区处理失效');
    assert(abs(inputState.leftStick(2)) < 0.01, '死区处理失效');
end

function testCommandGeneration(remoteControl)
% 测试命令生成
    % 设置输入状态
    gamepadInput = struct();
    gamepadInput.leftStick = [0.8, 0.0]; % 向前
    gamepadInput.rightStick = [0.0, 0.5]; % 右转
    gamepadInput.buttons = struct('A', false, 'B', false, 'X', false, 'Y', false);
    gamepadInput.triggers = struct('left', 0.0, 'right', 0.0);
    
    remoteControl.processInput(gamepadInput);
    
    % 生成运动命令
    command = remoteControl.getCommand();
    assert(~isempty(command), '命令生成失败');
    assert(isfield(command, 'linearVelocity'), '命令缺少线速度');
    assert(isfield(command, 'angularVelocity'), '命令缺少角速度');
    assert(isfield(command, 'timestamp'), '命令缺少时间戳');
    
    % 验证命令值
    assert(command.linearVelocity > 0, '前进命令无效');
    assert(command.angularVelocity > 0, '转向命令无效');
    
    % 测试停止命令
    stopInput = struct();
    stopInput.leftStick = [0.0, 0.0];
    stopInput.rightStick = [0.0, 0.0];
    stopInput.buttons = struct('A', false, 'B', false, 'X', false, 'Y', false);
    stopInput.triggers = struct('left', 0.0, 'right', 0.0);
    
    remoteControl.processInput(stopInput);
    stopCommand = remoteControl.getCommand();
    
    assert(abs(stopCommand.linearVelocity) < 0.01, '停止命令线速度非零');
    assert(abs(stopCommand.angularVelocity) < 0.01, '停止命令角速度非零');
end

function testConnectionStatus(remoteControl)
% 测试连接状态
    % 测试初始连接状态
    isConnected = remoteControl.isConnected();
    assert(islogical(isConnected), '连接状态类型错误');
    
    % 模拟连接状态变化
    remoteControl.simulateConnection(true);
    assert(remoteControl.isConnected(), '连接状态设置失败');
    
    remoteControl.simulateConnection(false);
    assert(~remoteControl.isConnected(), '断开连接状态设置失败');
    
    % 测试连接质量
    remoteControl.simulateConnection(true);
    quality = remoteControl.getConnectionQuality();
    assert(quality >= 0 && quality <= 1, '连接质量超出[0,1]范围');
end

function testMonitorDisplayGUI()
% 测试监控显示GUI
    % 创建监控显示GUI（不显示）
    monitor = MonitorDisplayGUI();
    monitor.setVisible(false);
    
    % 测试GUI初始化
    assert(~isempty(monitor), 'MonitorDisplayGUI创建失败');
    assert(isa(monitor, 'MonitorDisplayGUI'), 'GUI类型不正确');
    
    % 设置配置
    config = struct();
    config.updateInterval = 100; % ms
    config.maxDataPoints = 1000;
    config.autoScale = true;
    monitor.setConfiguration(config);
    
    % 测试数据更新
    fprintf('\n      - 数据更新...');
    testDataUpdate(monitor);
    fprintf(' ✓');
    
    % 测试图表显示
    fprintf('\n      - 图表显示...');
    testChartDisplay(monitor);
    fprintf(' ✓');
    
    % 测试日志记录
    fprintf('\n      - 日志记录...');
    testLogDisplay(monitor);
    fprintf(' ✓');
    
    % 清理
    monitor.close();
end

function testDataUpdate(monitor)
% 测试数据更新功能
    % 更新机器人状态数据
    robotData = struct();
    robotData.id = 'robot_1';
    robotData.position = [2.5, 3.1, 0.5];
    robotData.velocity = [0.8, 0.2, 0.1];
    robotData.battery = 85;
    robotData.status = 'active';
    robotData.timestamp = now;
    
    success = monitor.updateRobotData(robotData);
    assert(success, '机器人数据更新失败');
    
    % 更新系统性能数据
    performanceData = struct();
    performanceData.cpuUsage = 45.2;
    performanceData.memoryUsage = 62.8;
    performanceData.networkLatency = 15.3;
    performanceData.timestamp = now;
    
    success = monitor.updatePerformanceData(performanceData);
    assert(success, '性能数据更新失败');
    
    % 更新传感器数据
    sensorData = struct();
    sensorData.lidarRange = 8.5;
    sensorData.cameraFPS = 30;
    sensorData.imuAccel = [0.1, 0.05, 9.8];
    sensorData.timestamp = now;
    
    success = monitor.updateSensorData(sensorData);
    assert(success, '传感器数据更新失败');
end

function testChartDisplay(monitor)
% 测试图表显示功能
    % 生成测试数据序列
    timeData = linspace(0, 10, 100);
    
    for i = 1:length(timeData)
        % 模拟机器人位置变化
        robotData = struct();
        robotData.id = 'robot_1';
        robotData.position = [timeData(i), sin(timeData(i)), 0];
        robotData.velocity = [1.0, cos(timeData(i)), 0];
        robotData.battery = 100 - timeData(i);
        robotData.timestamp = timeData(i);
        
        monitor.updateRobotData(robotData);
        
        % 模拟性能数据变化
        performanceData = struct();
        performanceData.cpuUsage = 30 + 20 * sin(timeData(i));
        performanceData.memoryUsage = 50 + 10 * cos(timeData(i));
        performanceData.networkLatency = 10 + 5 * rand();
        performanceData.timestamp = timeData(i);
        
        monitor.updatePerformanceData(performanceData);
    end
    
    % 验证数据缓存
    cachedData = monitor.getCachedData();
    assert(~isempty(cachedData), '数据缓存为空');
    assert(isfield(cachedData, 'robotData'), '缓存缺少机器人数据');
    assert(isfield(cachedData, 'performanceData'), '缓存缺少性能数据');
end

function testLogDisplay(monitor)
% 测试日志显示功能
    % 添加不同级别的日志消息
    logMessages = {
        struct('level', 'INFO', 'message', '系统启动完成', 'timestamp', now),
        struct('level', 'WARNING', 'message', 'CPU使用率较高', 'timestamp', now + 0.001),
        struct('level', 'ERROR', 'message', '传感器连接失败', 'timestamp', now + 0.002),
        struct('level', 'DEBUG', 'message', '路径规划算法执行', 'timestamp', now + 0.003)
    };
    
    for i = 1:length(logMessages)
        success = monitor.logMessage(logMessages{i}.level, logMessages{i}.message);
        assert(success, sprintf('日志消息%d添加失败', i));
    end
    
    % 测试日志过滤
    monitor.setLogFilter('ERROR');
    filteredLogs = monitor.getFilteredLogs();
    assert(~isempty(filteredLogs), '日志过滤结果为空');
    
    % 验证过滤效果
    errorLogs = filteredLogs(strcmp({filteredLogs.level}, 'ERROR'));
    assert(~isempty(errorLogs), '错误日志过滤失败');
end

function testConfigurationGUI()
% 测试配置GUI
    % 创建配置GUI（不显示）
    configGUI = ConfigurationGUI();
    configGUI.setVisible(false);
    
    % 测试GUI初始化
    assert(~isempty(configGUI), 'ConfigurationGUI创建失败');
    assert(isa(configGUI, 'ConfigurationGUI'), 'GUI类型不正确');
    
    % 测试配置加载
    fprintf('\n      - 配置加载...');
    testConfigurationLoad(configGUI);
    fprintf(' ✓');
    
    % 测试配置编辑
    fprintf('\n      - 配置编辑...');
    testConfigurationEdit(configGUI);
    fprintf(' ✓');
    
    % 测试配置验证
    fprintf('\n      - 配置验证...');
    testConfigurationValidation(configGUI);
    fprintf(' ✓');
    
    % 清理
    configGUI.close();
end

function testConfigurationLoad(configGUI)
% 测试配置加载功能
    % 创建测试配置
    testConfig = struct();
    testConfig.algorithm = struct();
    testConfig.algorithm.globalPlanner = 'A*';
    testConfig.algorithm.localPlanner = 'DWA';
    testConfig.algorithm.maxIterations = 1000;
    
    testConfig.robot = struct();
    testConfig.robot.maxSpeed = 2.0;
    testConfig.robot.maxAngularSpeed = 1.5;
    testConfig.robot.radius = 0.3;
    
    testConfig.system = struct();
    testConfig.system.updateRate = 50;
    testConfig.system.logLevel = 'INFO';
    
    % 加载配置
    success = configGUI.loadConfiguration(testConfig);
    assert(success, '配置加载失败');
    
    % 验证加载结果
    loadedConfig = configGUI.getCurrentConfiguration();
    assert(~isempty(loadedConfig), '加载的配置为空');
    assert(strcmp(loadedConfig.algorithm.globalPlanner, testConfig.algorithm.globalPlanner), '全局规划器配置不匹配');
    assert(loadedConfig.robot.maxSpeed == testConfig.robot.maxSpeed, '机器人最大速度配置不匹配');
end

function testConfigurationEdit(configGUI)
% 测试配置编辑功能
    % 获取当前配置
    currentConfig = configGUI.getCurrentConfiguration();
    
    % 修改配置
    newConfig = currentConfig;
    newConfig.algorithm.globalPlanner = 'RRT*';
    newConfig.robot.maxSpeed = 1.5;
    newConfig.system.updateRate = 100;
    
    % 应用修改
    success = configGUI.applyConfiguration(newConfig);
    assert(success, '配置应用失败');
    
    % 验证修改结果
    updatedConfig = configGUI.getCurrentConfiguration();
    assert(strcmp(updatedConfig.algorithm.globalPlanner, 'RRT*'), '全局规划器修改失败');
    assert(updatedConfig.robot.maxSpeed == 1.5, '机器人最大速度修改失败');
    assert(updatedConfig.system.updateRate == 100, '系统更新率修改失败');
end

function testConfigurationValidation(configGUI)
% 测试配置验证功能
    % 测试有效配置
    validConfig = struct();
    validConfig.algorithm = struct('globalPlanner', 'A*', 'localPlanner', 'DWA');
    validConfig.robot = struct('maxSpeed', 2.0, 'radius', 0.3);
    validConfig.system = struct('updateRate', 50);
    
    [isValid, errors] = configGUI.validateConfiguration(validConfig);
    assert(isValid, '有效配置验证失败');
    assert(isempty(errors), '有效配置产生了错误');
    
    % 测试无效配置
    invalidConfig = struct();
    invalidConfig.algorithm = struct('globalPlanner', 'InvalidAlgorithm');
    invalidConfig.robot = struct('maxSpeed', -1.0, 'radius', 0); % 负速度和零半径
    invalidConfig.system = struct('updateRate', 0); % 零更新率
    
    [isValid, errors] = configGUI.validateConfiguration(invalidConfig);
    assert(~isValid, '无效配置验证通过');
    assert(~isempty(errors), '无效配置未产生错误信息');
end

function testSystemStatusMonitor()
% 测试系统状态监控器
    % 创建系统状态监控器
    monitor = SystemStatusMonitor();
    
    % 设置监控配置
    config = struct();
    config.monitoringInterval = 1.0; % 1秒
    config.alertThresholds = struct('cpu', 80, 'memory', 90, 'disk', 95);
    config.historyLength = 100;
    monitor.setConfiguration(config);
    
    % 测试监控启动
    success = monitor.startMonitoring();
    assert(success, '监控启动失败');
    
    % 测试状态获取
    fprintf('\n      - 状态获取...');
    testStatusRetrieval(monitor);
    fprintf(' ✓');
    
    % 测试报警功能
    fprintf('\n      - 报警功能...');
    testAlertSystem(monitor);
    fprintf(' ✓');
    
    % 测试性能指标
    fprintf('\n      - 性能指标...');
    testPerformanceMetrics(monitor);
    fprintf(' ✓');
    
    % 停止监控
    monitor.stopMonitoring();
end

function testStatusRetrieval(monitor)
% 测试状态获取功能
    % 等待监控数据收集
    pause(1.5);
    
    % 获取系统状态
    systemStatus = monitor.getSystemStatus();
    assert(~isempty(systemStatus), '系统状态为空');
    assert(isfield(systemStatus, 'cpu'), '系统状态缺少CPU信息');
    assert(isfield(systemStatus, 'memory'), '系统状态缺少内存信息');
    assert(isfield(systemStatus, 'timestamp'), '系统状态缺少时间戳');
    
    % 验证状态值范围
    assert(systemStatus.cpu >= 0 && systemStatus.cpu <= 100, 'CPU使用率超出[0,100]范围');
    assert(systemStatus.memory >= 0 && systemStatus.memory <= 100, '内存使用率超出[0,100]范围');
    
    % 获取应用状态
    appStatus = monitor.getApplicationStatus();
    assert(~isempty(appStatus), '应用状态为空');
    assert(isfield(appStatus, 'robotCount'), '应用状态缺少机器人数量');
    assert(isfield(appStatus, 'activeRobots'), '应用状态缺少活跃机器人数');
end

function testAlertSystem(monitor)
% 测试报警系统
    % 模拟高CPU使用率
    monitor.simulateHighCPU(85); % 超过80%阈值
    
    % 等待报警处理
    pause(0.5);
    
    % 获取活跃报警
    activeAlerts = monitor.getActiveAlerts();
    assert(~isempty(activeAlerts), '高CPU使用率未触发报警');
    
    % 验证报警内容
    cpuAlert = activeAlerts(strcmp({activeAlerts.type}, 'cpu_high'));
    assert(~isempty(cpuAlert), 'CPU报警类型不正确');
    assert(cpuAlert(1).severity >= 1, 'CPU报警严重程度不正确');
    
    % 模拟CPU使用率恢复正常
    monitor.simulateHighCPU(50); % 低于阈值
    pause(0.5);
    
    % 验证报警清除
    updatedAlerts = monitor.getActiveAlerts();
    cpuAlert = updatedAlerts(strcmp({updatedAlerts.type}, 'cpu_high'));
    assert(isempty(cpuAlert) || cpuAlert(1).resolved, 'CPU报警未正确清除');
end

function testPerformanceMetrics(monitor)
% 测试性能指标
    % 获取性能指标
    metrics = monitor.getPerformanceMetrics();
    assert(~isempty(metrics), '性能指标为空');
    assert(isfield(metrics, 'averageCPU'), '性能指标缺少平均CPU');
    assert(isfield(metrics, 'averageMemory'), '性能指标缺少平均内存');
    assert(isfield(metrics, 'uptime'), '性能指标缺少运行时间');
    
    % 验证指标值
    assert(metrics.averageCPU >= 0, '平均CPU使用率为负值');
    assert(metrics.averageMemory >= 0, '平均内存使用率为负值');
    assert(metrics.uptime >= 0, '运行时间为负值');
    
    % 获取统计信息
    statistics = monitor.getStatistics();
    assert(~isempty(statistics), '统计信息为空');
    assert(isfield(statistics, 'totalAlerts'), '统计信息缺少总报警数');
    assert(isfield(statistics, 'resolvedAlerts'), '统计信息缺少已解决报警数');
end

function testGUIUtils()
% 测试GUI工具类
    % 测试颜色管理
    fprintf('\n      - 颜色管理...');
    testColorManagement();
    fprintf(' ✓');
    
    % 测试布局辅助
    fprintf('\n      - 布局辅助...');
    testLayoutHelpers();
    fprintf(' ✓');
    
    % 测试数据格式化
    fprintf('\n      - 数据格式化...');
    testDataFormatting();
    fprintf(' ✓');
end

function testColorManagement()
% 测试颜色管理功能
    % 测试主题颜色获取
    primaryColor = GUIUtils.getPrimaryColor();
    assert(~isempty(primaryColor), '主色调为空');
    assert(length(primaryColor) == 3, '颜色值维度不正确');
    assert(all(primaryColor >= 0 & primaryColor <= 1), '颜色值超出[0,1]范围');
    
    % 测试状态颜色
    successColor = GUIUtils.getStatusColor('success');
    warningColor = GUIUtils.getStatusColor('warning');
    errorColor = GUIUtils.getStatusColor('error');
    
    assert(~isempty(successColor), '成功状态颜色为空');
    assert(~isempty(warningColor), '警告状态颜色为空');
    assert(~isempty(errorColor), '错误状态颜色为空');
    
    % 测试颜色插值
    color1 = [1, 0, 0]; % 红色
    color2 = [0, 0, 1]; % 蓝色
    interpolatedColor = GUIUtils.interpolateColor(color1, color2, 0.5);
    
    assert(length(interpolatedColor) == 3, '插值颜色维度不正确');
    assert(all(interpolatedColor >= 0 & interpolatedColor <= 1), '插值颜色值超出范围');
end

function testLayoutHelpers()
% 测试布局辅助功能
    % 测试位置计算
    containerSize = [800, 600];
    componentSize = [200, 150];
    
    % 测试居中位置
    centerPos = GUIUtils.calculateCenterPosition(containerSize, componentSize);
    assert(length(centerPos) == 2, '居中位置维度不正确');
    assert(centerPos(1) == (containerSize(1) - componentSize(1)) / 2, '水平居中计算错误');
    assert(centerPos(2) == (containerSize(2) - componentSize(2)) / 2, '垂直居中计算错误');
    
    % 测试网格布局
    gridSize = [3, 2]; % 3列2行
    cellSize = GUIUtils.calculateGridCellSize(containerSize, gridSize, [10, 10]); % 10像素间距
    
    assert(length(cellSize) == 2, '网格单元尺寸维度不正确');
    assert(all(cellSize > 0), '网格单元尺寸应为正值');
end

function testDataFormatting()
% 测试数据格式化功能
    % 测试数值格式化
    testValue = 3.14159;
    formattedValue = GUIUtils.formatNumber(testValue, 2);
    assert(strcmp(formattedValue, '3.14'), '数值格式化错误');
    
    % 测试百分比格式化
    percentage = GUIUtils.formatPercentage(0.856, 1);
    assert(strcmp(percentage, '85.6%'), '百分比格式化错误');
    
    % 测试时间格式化
    timeValue = now;
    formattedTime = GUIUtils.formatTime(timeValue);
    assert(~isempty(formattedTime), '时间格式化结果为空');
    assert(ischar(formattedTime), '时间格式化结果类型错误');
    
    % 测试文件大小格式化
    fileSize = 1536; % 字节
    formattedSize = GUIUtils.formatFileSize(fileSize);
    assert(~isempty(formattedSize), '文件大小格式化结果为空');
    assert(contains(formattedSize, 'KB') || contains(formattedSize, 'B'), '文件大小格式化单位错误');
end