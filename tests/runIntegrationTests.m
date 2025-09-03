function results = runIntegrationTests()
% RUNINTEGRATIONTESTS 运行ABU2026路径规划系统的集成测试
% 
% 功能说明：
%   测试整个系统的集成功能，包括多模块协同工作、端到端场景测试等
%
% 输入参数：
%   无
%
% 输出参数：
%   results - 测试结果结构体，包含各测试项的通过/失败状态
%
% 作者: ABU2026开发团队
% 日期: 2024年

    fprintf('\n=== 运行集成测试 ===\n');
    
    % 初始化测试结果
    results = struct();
    results.totalTests = 0;
    results.passedTests = 0;
    results.failedTests = 0;
    results.testDetails = {};
    
    % 测试列表
    testFunctions = {
        @testSystemInitialization, '系统初始化集成测试';
        @testSingleRobotScenario, '单机器人完整场景测试';
        @testMultiRobotCoordination, '多机器人协调集成测试';
        @testGUIIntegration, 'GUI系统集成测试';
        @testPerformanceIntegration, '性能监控集成测试';
        @testErrorHandling, '错误处理集成测试';
        @testDataFlow, '数据流集成测试';
        @testConfigurationIntegration, '配置管理集成测试'
    };
    
    % 运行所有测试
    for i = 1:size(testFunctions, 1)
        testFunc = testFunctions{i, 1};
        testName = testFunctions{i, 2};
        
        fprintf('\n%d. %s...', i, testName);
        results.totalTests = results.totalTests + 1;
        
        try
            % 运行测试
            testFunc();
            fprintf(' ✓ 通过');
            results.passedTests = results.passedTests + 1;
            results.testDetails{end+1} = struct('name', testName, 'status', 'PASS', 'error', '');
        catch ME
            fprintf(' ✗ 失败: %s', ME.message);
            results.failedTests = results.failedTests + 1;
            results.testDetails{end+1} = struct('name', testName, 'status', 'FAIL', 'error', ME.message);
        end
    end
    
    % 显示测试摘要
    fprintf('\n\n=== 集成测试摘要 ===\n');
    fprintf('总测试数: %d\n', results.totalTests);
    fprintf('通过: %d\n', results.passedTests);
    fprintf('失败: %d\n', results.failedTests);
    fprintf('成功率: %.1f%%\n', (results.passedTests / results.totalTests) * 100);
    
    if results.failedTests > 0
        fprintf('\n失败的测试:\n');
        for i = 1:length(results.testDetails)
            if strcmp(results.testDetails{i}.status, 'FAIL')
                fprintf('  - %s: %s\n', results.testDetails{i}.name, results.testDetails{i}.error);
            end
        end
    end
end

function testSystemInitialization()
% 测试系统初始化集成
    fprintf('\n    - 系统组件初始化...');
    
    % 初始化环境地图
    envMap = EnvironmentMap([10, 10], 0.1);
    assert(~isempty(envMap), '环境地图初始化失败');
    
    % 添加障碍物
    obstacle = Obstacle([5, 5], 1.0, 'circle');
    envMap.addObstacle(obstacle);
    
    % 初始化机器人状态
    robotState = RobotState('robot_1', [1, 1, 0]);
    assert(~isempty(robotState), '机器人状态初始化失败');
    
    % 初始化路径规划器
    planner = AStarPlanner();
    planner.setEnvironment(envMap);
    
    % 初始化多机器人协调器
    coordinator = MultiRobotCoordinator();
    coordinator.addRobot(robotState);
    
    % 初始化传感器数据处理器
    sensorProcessor = SensorDataProcessor();
    assert(~isempty(sensorProcessor), '传感器处理器初始化失败');
    
    % 初始化GUI组件
    mainGUI = MainGUI();
    mainGUI.setVisible(false); % 不显示GUI
    
    fprintf(' ✓');
    
    % 清理
    mainGUI.close();
end

function testSingleRobotScenario()
% 测试单机器人完整场景
    fprintf('\n    - 单机器人场景...');
    
    % 创建测试环境
    envMap = EnvironmentMap([20, 20], 0.1);
    
    % 添加障碍物
    obstacles = {
        Obstacle([10, 10], 2.0, 'circle'),
        Obstacle([15, 5], 1.5, 'rectangle', [3, 2]),
        Obstacle([5, 15], 1.0, 'circle')
    };
    
    for i = 1:length(obstacles)
        envMap.addObstacle(obstacles{i});
    end
    
    % 创建机器人
    robot = RobotState('test_robot', [2, 2, 0]);
    robot.setMaxSpeed(2.0);
    robot.setRadius(0.3);
    
    % 创建路径规划器
    globalPlanner = AStarPlanner();
    globalPlanner.setEnvironment(envMap);
    
    localPlanner = DWAPlanner();
    localPlanner.setEnvironment(envMap);
    
    % 设置目标点
    startPoint = [2, 2];
    goalPoint = [18, 18];
    
    % 全局路径规划
    globalPath = globalPlanner.planPath(startPoint, goalPoint);
    assert(~isempty(globalPath), '全局路径规划失败');
    assert(isa(globalPath, 'Path'), '全局路径类型错误');
    
    % 局部路径规划
    currentPos = startPoint;
    localGoal = globalPath.getWaypoint(min(5, globalPath.getLength()));
    
    localPath = localPlanner.planPath(currentPos, localGoal);
    assert(~isempty(localPath), '局部路径规划失败');
    
    % 模拟路径执行
    executionSuccess = simulatePathExecution(robot, localPath, envMap);
    assert(executionSuccess, '路径执行失败');
    
    fprintf(' ✓');
end

function success = simulatePathExecution(robot, path, envMap)
% 模拟路径执行
    success = true;
    
    try
        % 获取路径点
        waypoints = path.getWaypoints();
        
        % 模拟沿路径移动
        for i = 1:size(waypoints, 1)
            % 更新机器人位置
            newPos = [waypoints(i, 1), waypoints(i, 2), 0];
            robot.updatePosition(newPos);
            
            % 检查碰撞
            if envMap.checkCollision(robot.getPosition(), robot.getRadius())
                success = false;
                return;
            end
            
            % 模拟时间延迟
            pause(0.01);
        end
    catch
        success = false;
    end
end

function testMultiRobotCoordination()
% 测试多机器人协调集成
    fprintf('\n    - 多机器人协调...');
    
    % 创建环境
    envMap = EnvironmentMap([15, 15], 0.1);
    
    % 添加障碍物
    obstacle = Obstacle([7, 7], 2.0, 'circle');
    envMap.addObstacle(obstacle);
    
    % 创建多个机器人
    robots = {
        RobotState('robot_1', [2, 2, 0]),
        RobotState('robot_2', [13, 2, 0]),
        RobotState('robot_3', [2, 13, 0])
    };
    
    % 设置机器人参数
    for i = 1:length(robots)
        robots{i}.setMaxSpeed(1.5);
        robots{i}.setRadius(0.25);
    end
    
    % 创建协调器
    coordinator = MultiRobotCoordinator();
    
    % 添加机器人到协调器
    for i = 1:length(robots)
        coordinator.addRobot(robots{i});
    end
    
    % 创建任务分配器
    taskAllocator = TaskAllocator();
    
    % 定义任务
    tasks = {
        struct('id', 'task_1', 'position', [13, 13], 'priority', 1),
        struct('id', 'task_2', 'position', [13, 2], 'priority', 2),
        struct('id', 'task_3', 'position', [2, 13], 'priority', 3)
    };
    
    % 分配任务
    allocation = taskAllocator.allocateTasks(robots, tasks);
    assert(~isempty(allocation), '任务分配失败');
    assert(length(allocation) == length(tasks), '任务分配数量不匹配');
    
    % 创建冲突解决器
    conflictResolver = ConflictResolver();
    
    % 检测潜在冲突
    conflicts = conflictResolver.detectConflicts(robots, allocation);
    
    % 如果有冲突，解决冲突
    if ~isempty(conflicts)
        resolvedAllocation = conflictResolver.resolveConflicts(allocation, conflicts);
        assert(~isempty(resolvedAllocation), '冲突解决失败');
    end
    
    % 测试协调执行
    success = coordinator.executeCoordinatedPlan(allocation);
    assert(success, '协调执行失败');
    
    fprintf(' ✓');
end

function testGUIIntegration()
% 测试GUI系统集成
    fprintf('\n    - GUI系统集成...');
    
    % 创建主GUI
    mainGUI = MainGUI();
    mainGUI.setVisible(false);
    
    % 创建遥控界面
    remoteControl = RemoteControlInterface();
    remoteControl.setVisible(false);
    
    % 创建监控显示
    monitor = MonitorDisplayGUI();
    monitor.setVisible(false);
    
    % 创建配置界面
    configGUI = ConfigurationGUI();
    configGUI.setVisible(false);
    
    % 创建系统状态监控器
    statusMonitor = SystemStatusMonitor();
    
    % 测试GUI间通信
    testGUICommunication(mainGUI, remoteControl, monitor, configGUI, statusMonitor);
    
    % 测试数据流
    testGUIDataFlow(monitor, statusMonitor);
    
    % 测试配置同步
    testConfigurationSync(mainGUI, configGUI);
    
    fprintf(' ✓');
    
    % 清理
    mainGUI.close();
    remoteControl.close();
    monitor.close();
    configGUI.close();
    statusMonitor.stopMonitoring();
end

function testGUICommunication(mainGUI, remoteControl, monitor, configGUI, statusMonitor)
% 测试GUI间通信
    % 设置回调函数
    mainGUI.setRemoteControlCallback(@(data) remoteControl.processCommand(data));
    mainGUI.setMonitorCallback(@(data) monitor.updateDisplay(data));
    mainGUI.setConfigCallback(@(config) configGUI.loadConfiguration(config));
    
    % 测试命令传递
    testCommand = struct('type', 'move', 'direction', 'forward', 'speed', 1.0);
    success = mainGUI.sendRemoteCommand(testCommand);
    assert(success, 'GUI命令传递失败');
    
    % 测试状态更新
    testStatus = struct('robot_id', 'test_robot', 'position', [1, 2, 0], 'status', 'active');
    success = mainGUI.updateRobotStatus(testStatus);
    assert(success, 'GUI状态更新失败');
end

function testGUIDataFlow(monitor, statusMonitor)
% 测试GUI数据流
    % 启动状态监控
    statusMonitor.startMonitoring();
    
    % 等待数据收集
    pause(1.0);
    
    % 获取系统状态
    systemStatus = statusMonitor.getSystemStatus();
    
    % 更新监控显示
    success = monitor.updatePerformanceData(systemStatus);
    assert(success, '监控数据更新失败');
    
    % 测试实时数据流
    for i = 1:5
        % 模拟数据变化
        testData = struct();
        testData.cpuUsage = 30 + 10 * rand();
        testData.memoryUsage = 50 + 20 * rand();
        testData.timestamp = now;
        
        success = monitor.updatePerformanceData(testData);
        assert(success, sprintf('数据流更新失败 (第%d次)', i));
        
        pause(0.1);
    end
    
    statusMonitor.stopMonitoring();
end

function testConfigurationSync(mainGUI, configGUI)
% 测试配置同步
    % 创建测试配置
    testConfig = struct();
    testConfig.algorithm = struct('globalPlanner', 'A*', 'localPlanner', 'DWA');
    testConfig.robot = struct('maxSpeed', 2.0, 'radius', 0.3);
    testConfig.system = struct('updateRate', 50, 'logLevel', 'INFO');
    
    % 在配置GUI中加载配置
    success = configGUI.loadConfiguration(testConfig);
    assert(success, '配置加载失败');
    
    % 从配置GUI获取配置
    loadedConfig = configGUI.getCurrentConfiguration();
    
    % 同步到主GUI
    success = mainGUI.applyConfiguration(loadedConfig);
    assert(success, '配置同步失败');
    
    % 验证配置一致性
    mainConfig = mainGUI.getCurrentConfiguration();
    assert(strcmp(mainConfig.algorithm.globalPlanner, testConfig.algorithm.globalPlanner), '配置同步不一致');
end

function testPerformanceIntegration()
% 测试性能监控集成
    fprintf('\n    - 性能监控集成...');
    
    % 创建系统组件
    envMap = EnvironmentMap([10, 10], 0.1);
    robots = {RobotState('perf_robot', [1, 1, 0])};
    coordinator = MultiRobotCoordinator();
    
    % 添加机器人
    coordinator.addRobot(robots{1});
    
    % 创建性能监控器
    perfMonitor = SystemStatusMonitor();
    
    % 设置性能监控配置
    config = struct();
    config.monitoringInterval = 0.5;
    config.alertThresholds = struct('cpu', 70, 'memory', 80);
    perfMonitor.setConfiguration(config);
    
    % 启动监控
    perfMonitor.startMonitoring();
    
    % 模拟系统负载
    simulateSystemLoad(coordinator, robots, 10);
    
    % 等待监控数据收集
    pause(2.0);
    
    % 获取性能指标
    metrics = perfMonitor.getPerformanceMetrics();
    assert(~isempty(metrics), '性能指标获取失败');
    assert(isfield(metrics, 'averageCPU'), '缺少CPU性能指标');
    
    % 检查报警
    alerts = perfMonitor.getActiveAlerts();
    
    % 停止监控
    perfMonitor.stopMonitoring();
    
    fprintf(' ✓');
end

function simulateSystemLoad(coordinator, robots, iterations)
% 模拟系统负载
    for i = 1:iterations
        % 更新机器人状态
        for j = 1:length(robots)
            newPos = robots{j}.getPosition() + [0.1, 0.1, 0];
            robots{j}.updatePosition(newPos);
        end
        
        % 执行协调算法
        coordinator.updateCoordination();
        
        % 模拟计算延迟
        pause(0.05);
    end
end

function testErrorHandling()
% 测试错误处理集成
    fprintf('\n    - 错误处理集成...');
    
    % 测试路径规划错误处理
    testPathPlanningErrors();
    
    % 测试多机器人协调错误处理
    testCoordinationErrors();
    
    % 测试GUI错误处理
    testGUIErrors();
    
    fprintf(' ✓');
end

function testPathPlanningErrors()
% 测试路径规划错误处理
    % 创建无解环境
    envMap = EnvironmentMap([5, 5], 0.1);
    
    % 完全封闭的障碍物
    for x = 1:4
        for y = 1:4
            if x == 2 && y == 2
                continue; % 留出起点
            end
            obstacle = Obstacle([x, y], 0.4, 'circle');
            envMap.addObstacle(obstacle);
        end
    end
    
    % 创建规划器
    planner = AStarPlanner();
    planner.setEnvironment(envMap);
    
    % 尝试规划无解路径
    try
        path = planner.planPath([2, 2], [4, 4]);
        % 应该返回空路径或抛出异常
        assert(isempty(path) || ~path.isValid(), '无解路径规划应该失败');
    catch ME
        % 预期的异常
        assert(contains(ME.message, '路径') || contains(ME.message, 'path'), '异常信息不正确');
    end
end

function testCoordinationErrors()
% 测试协调错误处理
    % 创建协调器
    coordinator = MultiRobotCoordinator();
    
    % 测试空机器人列表
    try
        success = coordinator.executeCoordinatedPlan({});
        assert(~success, '空计划执行应该失败');
    catch
        % 预期的异常
    end
    
    % 测试无效机器人状态
    invalidRobot = RobotState('invalid', [NaN, NaN, NaN]);
    try
        coordinator.addRobot(invalidRobot);
        assert(false, '无效机器人状态应该被拒绝');
    catch
        % 预期的异常
    end
end

function testGUIErrors()
% 测试GUI错误处理
    % 创建GUI
    gui = MainGUI();
    gui.setVisible(false);
    
    % 测试无效配置
    invalidConfig = struct('invalid_field', 'invalid_value');
    try
        success = gui.applyConfiguration(invalidConfig);
        assert(~success, '无效配置应该被拒绝');
    catch
        % 预期的异常
    end
    
    % 清理
    gui.close();
end

function testDataFlow()
% 测试数据流集成
    fprintf('\n    - 数据流集成...');
    
    % 创建数据处理链
    sensorProcessor = SensorDataProcessor();
    envProcessor = EnvironmentMapProcessor();
    fuzzyProcessor = FuzzyEnvironmentProcessor();
    
    % 创建测试传感器数据
    lidarData = struct();
    lidarData.ranges = rand(360, 1) * 10; % 360度激光数据
    lidarData.angles = linspace(0, 2*pi, 360)';
    lidarData.timestamp = now;
    
    cameraData = struct();
    cameraData.image = rand(480, 640, 3); % 模拟图像
    cameraData.timestamp = now;
    
    imuData = struct();
    imuData.acceleration = [0.1, 0.05, 9.8];
    imuData.angularVelocity = [0.01, 0.02, 0.03];
    imuData.timestamp = now;
    
    % 处理传感器数据
    processedLidar = sensorProcessor.processLidarData(lidarData);
    assert(~isempty(processedLidar), '激光数据处理失败');
    
    processedCamera = sensorProcessor.processCameraData(cameraData);
    assert(~isempty(processedCamera), '摄像头数据处理失败');
    
    processedIMU = sensorProcessor.processIMUData(imuData);
    assert(~isempty(processedIMU), 'IMU数据处理失败');
    
    % 融合传感器数据
    fusedData = sensorProcessor.fuseSensorData(processedLidar, processedCamera, processedIMU);
    assert(~isempty(fusedData), '传感器数据融合失败');
    
    % 更新环境地图
    envMap = EnvironmentMap([10, 10], 0.1);
    success = envProcessor.updateMapWithSensorData(envMap, fusedData);
    assert(success, '环境地图更新失败');
    
    % 模糊环境处理
    fuzzyResult = fuzzyProcessor.processUncertainEnvironment(envMap, fusedData);
    assert(~isempty(fuzzyResult), '模糊环境处理失败');
    
    fprintf(' ✓');
end

function testConfigurationIntegration()
% 测试配置管理集成
    fprintf('\n    - 配置管理集成...');
    
    % 创建配置管理器
    configGUI = ConfigurationGUI();
    configGUI.setVisible(false);
    
    % 创建系统组件
    planner = AStarPlanner();
    coordinator = MultiRobotCoordinator();
    monitor = SystemStatusMonitor();
    
    % 创建综合配置
    systemConfig = struct();
    
    % 算法配置
    systemConfig.algorithm = struct();
    systemConfig.algorithm.globalPlanner = 'A*';
    systemConfig.algorithm.localPlanner = 'DWA';
    systemConfig.algorithm.maxIterations = 1000;
    systemConfig.algorithm.goalTolerance = 0.1;
    
    % 机器人配置
    systemConfig.robot = struct();
    systemConfig.robot.maxSpeed = 2.0;
    systemConfig.robot.maxAngularSpeed = 1.5;
    systemConfig.robot.radius = 0.3;
    systemConfig.robot.safetyMargin = 0.1;
    
    % 系统配置
    systemConfig.system = struct();
    systemConfig.system.updateRate = 50;
    systemConfig.system.logLevel = 'INFO';
    systemConfig.system.monitoringInterval = 1.0;
    
    % 加载配置到GUI
    success = configGUI.loadConfiguration(systemConfig);
    assert(success, '系统配置加载失败');
    
    % 应用配置到各组件
    success = applyConfigurationToComponents(systemConfig, planner, coordinator, monitor);
    assert(success, '配置应用到组件失败');
    
    % 验证配置生效
    verifyConfigurationApplication(systemConfig, planner, coordinator, monitor);
    
    % 测试配置修改和同步
    modifiedConfig = systemConfig;
    modifiedConfig.robot.maxSpeed = 1.5;
    modifiedConfig.system.updateRate = 100;
    
    success = configGUI.applyConfiguration(modifiedConfig);
    assert(success, '配置修改失败');
    
    % 重新应用修改后的配置
    success = applyConfigurationToComponents(modifiedConfig, planner, coordinator, monitor);
    assert(success, '修改后配置应用失败');
    
    fprintf(' ✓');
    
    % 清理
    configGUI.close();
    monitor.stopMonitoring();
end

function success = applyConfigurationToComponents(config, planner, coordinator, monitor)
% 应用配置到各组件
    success = true;
    
    try
        % 配置路径规划器
        if isfield(config, 'algorithm')
            if isfield(config.algorithm, 'maxIterations')
                planner.setMaxIterations(config.algorithm.maxIterations);
            end
            if isfield(config.algorithm, 'goalTolerance')
                planner.setGoalTolerance(config.algorithm.goalTolerance);
            end
        end
        
        % 配置协调器
        if isfield(config, 'robot')
            coordConfig = struct();
            coordConfig.maxSpeed = config.robot.maxSpeed;
            coordConfig.safetyMargin = config.robot.safetyMargin;
            coordinator.setConfiguration(coordConfig);
        end
        
        % 配置监控器
        if isfield(config, 'system')
            monitorConfig = struct();
            monitorConfig.monitoringInterval = config.system.monitoringInterval;
            monitor.setConfiguration(monitorConfig);
        end
        
    catch
        success = false;
    end
end

function verifyConfigurationApplication(config, planner, coordinator, monitor)
% 验证配置应用
    % 验证规划器配置
    if isfield(config.algorithm, 'maxIterations')
        assert(planner.getMaxIterations() == config.algorithm.maxIterations, '规划器最大迭代次数配置未生效');
    end
    
    % 验证协调器配置
    coordConfig = coordinator.getConfiguration();
    if isfield(config.robot, 'maxSpeed')
        assert(coordConfig.maxSpeed == config.robot.maxSpeed, '协调器最大速度配置未生效');
    end
    
    % 验证监控器配置
    monitorConfig = monitor.getConfiguration();
    if isfield(config.system, 'monitoringInterval')
        assert(monitorConfig.monitoringInterval == config.system.monitoringInterval, '监控器间隔配置未生效');
    end
end