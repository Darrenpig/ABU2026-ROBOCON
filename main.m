function main()
% ABU2026机器人路径规划系统主函数
% 功能：系统初始化、多机器人协调控制、GUI界面管理
% 作者：ABU2026开发团队
% 版本：v1.0
% 日期：2025年

%% ========================================================================
%% 1. 系统初始化和配置加载
%% ========================================================================

fprintf('\n=== ABU2026机器人路径规划系统启动 ===\n');
fprintf('\n=== NEC ===\n');
fprintf('系统版本：v1.0\n');
fprintf('启动时间：%s\n\n', char(datetime('now')));

try
    % 添加项目路径到MATLAB搜索路径
    fprintf('正在初始化系统路径...\n');
    addProjectPaths();
    
    % 加载系统配置
    fprintf('正在加载系统配置...\n');
    config = loadSystemConfiguration();
    
    % 验证系统依赖
    fprintf('正在验证系统依赖...\n');
    validateSystemDependencies();
    
    fprintf('系统初始化完成！\n\n');
    
catch ME
    fprintf('错误：系统初始化失败！\n');
    fprintf('错误信息：%s\n', ME.message);
    return;
end

%% ========================================================================
%% 2. 环境地图创建和加载
%% ========================================================================

try
    fprintf('正在初始化环境地图...\n');
    
    % 创建环境地图实例
    environmentMap = EnvironmentMap([config.map.width, config.map.height], config.map.resolution);
    
    % 加载预设地图或创建默认地图
    if isfield(config, 'map_file') && exist(config.map_file, 'file')
        fprintf('正在加载地图文件：%s\n', config.map_file);
        environmentMap.loadFromFile(config.map_file);
    else
        fprintf('创建默认竞赛环境地图...\n');
        createDefaultCompetitionMap(environmentMap, config);
    end
    
    % 初始化环境感知模块
    fprintf('正在初始化环境感知模块...\n');
    sensorProcessor = SensorDataProcessor();
    mapProcessor = EnvironmentMapProcessor();
    fuzzyProcessor = FuzzyEnvironmentProcessor();
    
    fprintf('环境地图初始化完成！\n\n');
    
catch ME
    fprintf('错误：环境地图初始化失败！\n');
    fprintf('错误信息：%s\n', ME.message);
    return;
end

%% ========================================================================
%% 3. 多机器人系统初始化
%% ========================================================================

try
    fprintf('正在初始化多机器人系统...\n');
    
    % 创建机器人状态数组
    robots = cell(config.robot.count, 1);
    for i = 1:config.robot.count
        % 初始化机器人状态
        robots{i} = RobotState(sprintf('robot_%d', i));
        
        % 初始化用户数据字段用于存储路径信息
        robots{i}.userData = struct();
        robots{i}.userData.globalPath = [];
        robots{i}.userData.localPath = [];
        
        % 设置初始位置 (转换为3D坐标 [x, y, theta])
        initialPos = [config.robot.initial_positions(i, :), config.robot.initial_orientations(i)];
        robots{i}.updatePosition(initialPos);
        
        % 设置初始速度
        robots{i}.updateVelocity([0, 0, 0]);
        
        % 设置状态
        robots{i}.setStatus('idle');
        
        pos = robots{i}.position;
        fprintf('机器人 %d 初始化完成，位置：[%.2f, %.2f, %.2f]\n', i, pos(1), pos(2), pos(3));
    end
    
    % 初始化多机器人协调器
    fprintf('正在创建多机器人协调器...\n');
    coordinator = MultiRobotCoordinator();
    
    % 注册机器人到协调器
    for i = 1:config.robot.count
        robotId = sprintf('robot_%d', i);
        coordinator.registerRobot(robotId, robots{i});
    end
    
    % 初始化路径规划器
    fprintf('正在初始化路径规划器...\n');
    globalPlanners = initializeGlobalPlanners(environmentMap, config);
    localPlanners = initializeLocalPlanners(environmentMap, config);
    
    % 初始化任务管理器
    fprintf('正在初始化任务管理器...\n');
    taskManager = TaskManager();
    
    fprintf('多机器人系统初始化完成！\n\n');
    
catch ME
    fprintf('错误：多机器人系统初始化失败！\n');
    fprintf('错误信息：%s\n', ME.message);
    return;
end

%% ========================================================================
%% 4. GUI界面启动
%% ========================================================================

try
    fprintf('正在启动GUI界面...\n');
    
    % 创建主GUI界面
    mainGUI = MainControlGUI([], config);
    mainGUI.show();
    
    % 创建遥控界面
    remoteControl = RemoteControlInterface(config);
    
    % 创建监控显示界面
    monitorDisplay = MonitorDisplayGUI(config);
    
    % 创建配置界面
    configGUI = ConfigurationGUI(config);
    
    % 创建系统状态监控器
    statusMonitor = SystemStatusMonitor();
    statusMonitor.start();
    
    % 设置GUI回调函数
    setupGUICallbacks(mainGUI, remoteControl, monitorDisplay, configGUI, ...
                     robots, coordinator, taskManager);
    
    fprintf('GUI界面启动完成！\n\n');
    
catch ME
    fprintf('错误：GUI界面启动失败！\n');
    fprintf('错误信息：%s\n', ME.message);
    return;
end

%% ========================================================================
%% 5. 主控制循环
%% ========================================================================

fprintf('=== 系统启动完成，进入主控制循环 ===\n\n');

% 主循环控制变量
systemRunning = true;
loopCounter = 0;
startTime = tic;
lastUpdateTime = tic;

% 主控制循环
while systemRunning
    try
        loopCounter = loopCounter + 1;
        currentTime = toc(startTime);
        deltaTime = toc(lastUpdateTime);
        lastUpdateTime = tic;
        
        % 检查系统退出条件
        if checkSystemExitCondition(mainGUI)
            fprintf('接收到系统退出信号...\n');
            break;
        end
        
        %% 5.1 传感器数据处理
        if mod(loopCounter, config.control.sensor_update_interval) == 0
            % 模拟传感器数据获取和处理
            processSensorData(robots, sensorProcessor, environmentMap);
            
            % 更新环境地图
            updateEnvironmentMap(mapProcessor, fuzzyProcessor, environmentMap);
        end
        
        %% 5.2 多机器人协调控制
        if mod(loopCounter, config.control.coordination_update_interval) == 0
            % 执行任务分配
            taskManager.updateTaskAllocation();
            
            % 执行协调控制
            coordinator.updateCoordination(deltaTime);
            
            % 冲突检测和解决
            coordinator.resolveConflicts();
        end
        
        %% 5.3 路径规划和执行
        for i = 1:length(robots)
            robot = robots{i};
            
            % 检查是否需要重新规划路径
            if needsReplanning(robot, environmentMap)
                % 全局路径规划
                target = [10.0, 4.0]; % 使用固定目标点进行测试
                if ~isempty(target)
                    globalPath = planGlobalPath(robot, environmentMap, globalPlanners, config);
                    % 将路径存储在机器人的用户数据中
                    robot.userData.globalPath = globalPath;
                end
                
                % 局部路径规划
                if isfield(robot.userData, 'globalPath') && ~isempty(robot.userData.globalPath)
                    localPath = planLocalPath(robot, environmentMap, localPlanners, config);
                    robot.userData.localPath = localPath;
                end
            end
            
            % 执行路径跟踪
            if isfield(robot.userData, 'localPath') && ~isempty(robot.userData.localPath)
                executePathTracking(robot, deltaTime, config);
            end
        end
        
        %% 5.4 GUI界面更新
        if mod(loopCounter, config.control.gui_update_interval) == 0
            % 更新监控显示
            monitorDisplay.updateDisplay(robots, environmentMap, currentTime);
            
            % 更新系统状态
            statusMonitor.updateStatus(robots, coordinator, currentTime);
            
            % 处理GUI事件
            drawnow;
        end
        
        %% 5.5 性能监控和日志记录
        if mod(loopCounter, config.control.log_interval) == 0
            logSystemStatus(robots, coordinator, currentTime, loopCounter);
        end
        
        % 控制循环频率
        pause(config.control.loop_period);
        
    catch ME
        fprintf('警告：主控制循环出现异常！\n');
        fprintf('错误信息：%s\n', ME.message);
        fprintf('继续运行...\n\n');
        
        % 记录错误日志
        logError(ME, currentTime, loopCounter);
    end
end

%% ========================================================================
%% 6. 系统关闭和资源清理
%% ========================================================================

fprintf('\n=== 正在关闭系统 ===\n');

try
    % 停止所有机器人
    fprintf('正在停止所有机器人...\n');
    for i = 1:length(robots)
        robots{i}.updateVelocity([0, 0, 0]);
        robots{i}.setStatus('stopped');
    end
    
    % 停止系统监控
    fprintf('正在停止系统监控...\n');
    statusMonitor.stopMonitoring();
    
    % 保存系统日志和数据
    fprintf('正在保存系统数据...\n');
    saveSystemData(robots, environmentMap, config, currentTime);
    
    % 关闭GUI界面
    fprintf('正在关闭GUI界面...\n');
    closeGUIInterfaces(mainGUI, remoteControl, monitorDisplay, configGUI);
    
    % 清理资源
    fprintf('正在清理系统资源...\n');
    cleanupSystemResources();
    
    fprintf('系统关闭完成！\n');
    fprintf('总运行时间：%.2f 秒\n', toc(startTime));
    fprintf('总循环次数：%d\n', loopCounter);
    
catch ME
    fprintf('警告：系统关闭过程中出现异常！\n');
    fprintf('错误信息：%s\n', ME.message);
end

fprintf('\n=== ABU2026系统已退出 ===\n');

end

%% ========================================================================
%% 辅助函数定义
%% ========================================================================

function addProjectPaths()
% 添加项目路径到MATLAB搜索路径
    projectRoot = fileparts(mfilename('fullpath'));
    addpath(genpath(fullfile(projectRoot, 'src')));
    addpath(genpath(fullfile(projectRoot, 'examples')));
    addpath(genpath(fullfile(projectRoot, 'tests')));
end

function config = loadSystemConfiguration()
% 加载系统配置参数
    config = struct();
    
    % 地图配置
    config.map.width = 12.0;          % 地图宽度(米)
    config.map.height = 8.0;          % 地图高度(米)
    config.map.resolution = 0.05;     % 地图分辨率(米/像素)
    
    % 机器人配置
    config.robot.count = 2;           % 机器人数量
    config.robot.initial_positions = [1.0, 1.0; 1.0, 7.0];  % 初始位置
    config.robot.initial_orientations = [0; 0];              % 初始朝向
    config.robot.max_velocity = 2.0;  % 最大速度(米/秒)
    config.robot.max_acceleration = 1.0; % 最大加速度(米/秒²)
    
    % 控制参数
    config.control.loop_period = 0.05;           % 主循环周期(秒)
    config.control.sensor_update_interval = 2;   % 传感器更新间隔(循环次数)
    config.control.coordination_update_interval = 1; % 协调更新间隔
    config.control.gui_update_interval = 4;      % GUI更新间隔
    config.control.log_interval = 20;            % 日志记录间隔
end

function validateSystemDependencies()
% 验证系统依赖项
    % 工具箱许可证名称映射
    toolboxInfo = {
        'Robotics_System_Toolbox', 'Robotics System Toolbox';
        'Navigation_Toolbox', 'Navigation Toolbox'
    };
    
    for i = 1:size(toolboxInfo, 1)
        licenseKey = toolboxInfo{i, 1};
        displayName = toolboxInfo{i, 2};
        
        % 检查许可证是否可用
        if ~license('test', licenseKey)
            warning('缺少工具箱：%s', displayName);
        else
            % 进一步检查工具箱是否实际安装
            try
                % 尝试调用工具箱的基本函数来验证安装
                if strcmp(licenseKey, 'Robotics_System_Toolbox')
                    % 检查是否有robotics工具箱的基本函数
                    if ~exist('robotics.RigidBodyTree', 'class')
                        warning('Robotics System Toolbox 许可证可用但工具箱未正确安装');
                    end
                elseif strcmp(licenseKey, 'Navigation_Toolbox')
                    % 检查是否有navigation工具箱的基本函数
                    if ~exist('nav.StateSpace', 'class')
                        warning('Navigation Toolbox 许可证可用但工具箱未正确安装');
                    end
                end
            catch
                % 如果检查失败，给出提示但不中断程序
                warning('%s 可能未正确安装或版本不兼容', displayName);
            end
        end
    end
end

function createDefaultCompetitionMap(environmentMap, ~)
% 创建默认的ABU竞赛环境地图
    % 添加边界障碍物
    environmentMap.addBoundaryObstacles();
    
    % 添加竞赛场地特定障碍物
    % 中央分隔区域 (位置[5.5, 3.5], 大小[1.0, 1.0])
    environmentMap.addObstacle([5.0, 3.0], [6.0, 4.0]);
    
    % 起始区域障碍物 (位置[2.0, 1.5], 大小[0.5, 0.5])
    environmentMap.addObstacle([1.75, 1.25], [2.25, 1.75]);
    environmentMap.addObstacle([1.75, 6.25], [2.25, 6.75]);
    
    % 目标区域 (位置[10.0, 4.0], 大小[0.8, 0.8])
    environmentMap.addObstacle([9.6, 3.6], [10.4, 4.4]);
end

function globalPlanners = initializeGlobalPlanners(environmentMap, config)
% 初始化全局路径规划器
    globalPlanners = struct();
    globalPlanners.astar = AStarPlanner();
    globalPlanners.rrt = RRTStarPlanner();
    globalPlanners.dijkstra = DijkstraPlanner();
end

function localPlanners = initializeLocalPlanners(environmentMap, config)
% 初始化局部路径规划器
    localPlanners = struct();
    localPlanners.dwa = DWAPlanner();
    localPlanners.teb = TEBPlanner();
    localPlanners.vfh = VFHPlanner();
end

function setupGUICallbacks(mainGUI, remoteControl, monitorDisplay, configGUI, ...
                          robots, coordinator, taskManager)
% 设置GUI回调函数
    % 这里设置各种GUI事件的回调函数
    % 具体实现根据GUI组件的接口来定义
end

function exitCondition = checkSystemExitCondition(mainGUI)
% 检查系统退出条件
    exitCondition = false;
    
    % 检查GUI关闭信号
    if ~isvalid(mainGUI) || ~mainGUI.getIsRunning()
        exitCondition = true;
    end
    
    % 检查键盘中断
    if exist('OCTAVE_VERSION', 'builtin')
        % Octave环境下的处理
        exitCondition = false;
    else
        % MATLAB环境下的处理
        drawnow;
    end
end

function processSensorData(robots, sensorProcessor, environmentMap)
% 处理传感器数据
    for i = 1:length(robots)
        robot = robots{i};
        
        % 模拟激光雷达数据
        laserData = simulateLaserData(robot, environmentMap);
        sensorProcessor.processLaserData(laserData);
        
        % 模拟IMU数据
        imuData = simulateIMUData(robot);
        sensorProcessor.processIMUData(imuData);
    end
end

function updateEnvironmentMap(mapProcessor, fuzzyProcessor, environmentMap)
% 更新环境地图
    % 处理动态障碍物
    mapProcessor.updateDynamicObstacles(environmentMap);
    
    % 模糊环境处理
    fuzzyProcessor.processUncertainty(environmentMap);
end

function needsReplan = needsReplanning(robot, environmentMap)
% 判断是否需要重新规划路径
    needsReplan = false;
    
    % 检查是否有全局路径
    if ~isfield(robot, 'userData') || ~isfield(robot.userData, 'globalPath') || isempty(robot.userData.globalPath)
        needsReplan = true;
        return;
    end
    
    % 检查是否偏离路径太远
    currentPos = robot.position;
    if length(currentPos) == 3
        currentPos = currentPos(1:2); % 只取x,y坐标
    end
    
    % 找到最近的路径点
    globalPath = robot.userData.globalPath;
    distances = zeros(size(globalPath, 1), 1);
    for i = 1:size(globalPath, 1)
        distances(i) = norm(currentPos - globalPath(i, 1:2));
    end
    
    minDistance = min(distances);
    if minDistance > 0.5 % 偏离路径超过0.5米
        needsReplan = true;
    end
end

function globalPath = planGlobalPath(robot, environmentMap, globalPlanners, config)
% 执行全局路径规划
    try
        % 使用A*算法作为默认全局规划器
        position = robot.position(1:2); % 只使用x,y坐标
        target = [10.0, 4.0]; % 使用固定目标点
        globalPath = globalPlanners.astar.planPath(position, target);
        
        if isempty(globalPath)
            % 如果A*失败，尝试RRT*
            globalPath = globalPlanners.rrt.planPath(position, target);
        end
        
    catch ME
        fprintf('全局路径规划失败：%s\n', ME.message);
        globalPath = [];
    end
end

function localPath = planLocalPath(robot, environmentMap, localPlanners, config)
% 执行局部路径规划
    try
        % 使用DWA算法作为默认局部规划器
        position = robot.position(1:2); % 只使用x,y坐标
        globalPath = robot.userData.globalPath;
        localPath = localPlanners.dwa.planPath(position, globalPath);
        
    catch ME
        fprintf('局部路径规划失败：%s\n', ME.message);
        localPath = [];
    end
end

function executePathTracking(robot, deltaTime, config)
% 执行路径跟踪控制
    if ~isfield(robot.userData, 'localPath') || isempty(robot.userData.localPath)
        return;
    end
    
    localPath = robot.userData.localPath;
    
    % 简单的路径跟踪控制器
    targetPoint = localPath(1, :);
    position = robot.position;
    direction = targetPoint - position(1:2);  % 只使用x,y坐标
    distance = norm(direction);
    
    if distance > 0.1  % 距离阈值
        % 计算期望速度
        desiredVelocity = direction / distance * min(config.robot.max_velocity, distance);
        
        % 更新机器人状态
        newVelocity = [desiredVelocity, 0];  % 添加角速度分量
        robot.updateVelocity(newVelocity);
        
        velocity = robot.velocity;
        newPosition = position + [velocity(1:2), 0] * deltaTime;
        robot.updatePosition(newPosition);
        
        % 更新朝向
        newOrientation = atan2(direction(2), direction(1));
        robot.position(3) = newOrientation;
    else
        % 到达当前目标点，移除该点
        localPath(1, :) = [];
        robot.userData.localPath = localPath;
    end
end

function logSystemStatus(robots, coordinator, currentTime, loopCounter)
% 记录系统状态日志
    fprintf('[%.2fs] 循环 %d - ', currentTime, loopCounter);
    
    for i = 1:length(robots)
        robot = robots{i};
        pos = robot.position;
        fprintf('机器人%d:[%.2f,%.2f] ', i, pos(1), pos(2));
    end
    
    fprintf('\n');
end

function logError(ME, currentTime, loopCounter)
% 记录错误日志
    fprintf('[错误 %.2fs] 循环 %d: %s\n', currentTime, loopCounter, ME.message);
end

function saveSystemData(robots, environmentMap, config, totalTime)
% 保存系统数据
    timestamp = char(datetime('now'), 'yyyyMMdd_HHmmss');
    filename = sprintf('abu2026_data_%s.mat', timestamp);
    
    save(filename, 'robots', 'environmentMap', 'config', 'totalTime');
    fprintf('系统数据已保存到：%s\n', filename);
end

function closeGUIInterfaces(mainGUI, remoteControl, monitorDisplay, configGUI)
% 关闭GUI界面
    try
        if isvalid(mainGUI)
            mainGUI.close();
        end
        if isvalid(remoteControl)
            remoteControl.close();
        end
        if isvalid(monitorDisplay)
            monitorDisplay.close();
        end
        if isvalid(configGUI)
            configGUI.close();
        end
    catch ME
        fprintf('关闭GUI时出现错误：%s\n', ME.message);
    end
end

function cleanupSystemResources()
% 清理系统资源
    % 清理全局变量
    clear global;
    
    % 强制垃圾回收
    if exist('memory', 'builtin')
        memory;
    end
end

% 模拟传感器数据的辅助函数
function laserData = simulateLaserData(robot, environmentMap)
% 模拟激光雷达数据
    laserData = struct();
    laserData.ranges = rand(360, 1) * 10;  % 简化的模拟数据
    laserData.angles = (0:359) * pi / 180;
    laserData.timestamp = datetime('now');
end

function imuData = simulateIMUData(robot)
% 模拟IMU数据
    imuData = struct();
    imuData.acceleration = [0, 0, 9.81] + randn(1, 3) * 0.1;
    imuData.angular_velocity = randn(1, 3) * 0.01;
    imuData.orientation = [robot.position(3), 0, 0];
    imuData.timestamp = datetime('now');
end