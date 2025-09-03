function multiRobotExample()
% MULTIROBOTEXAMPLE ABU2026多机器人协调示例
% 
% 功能说明：
%   演示ABU2026多机器人协调控制系统的使用方法，包括：
%   - 多机器人初始化和配置
%   - 任务分配和协调控制
%   - 冲突检测和解决
%   - 编队控制和协同搬运
%   - 实时监控和可视化
%
% 作者: ABU2026开发团队
% 日期: 2024年

    fprintf('=== ABU2026多机器人协调示例 ===\n\n');
    
    % 1. 创建环境和障碍物
    fprintf('1. 创建比赛环境...\n');
    [envMap, obstacles] = createCompetitionEnvironment();
    
    % 2. 初始化多机器人系统
    fprintf('\n2. 初始化多机器人系统...\n');
    robots = initializeRobots();
    
    % 3. 创建协调控制器
    fprintf('\n3. 创建协调控制器...\n');
    coordinator = createCoordinator(envMap, robots);
    
    % 4. 演示场景1：单遥控+单自动协同
    fprintf('\n4. 演示场景1：单遥控+单自动协同...\n');
    demonstrateRemoteAutoCoordination(coordinator, robots, envMap);
    
    % 5. 演示场景2：多机器人搬运任务
    fprintf('\n5. 演示场景2：多机器人搬运任务...\n');
    demonstrateCooperativeTransport(coordinator, robots, envMap);
    
    % 6. 演示场景3：区域覆盖任务
    fprintf('\n6. 演示场景3：区域覆盖任务...\n');
    demonstrateAreaCoverage(coordinator, robots, envMap);
    
    % 7. 性能统计和分析
    fprintf('\n7. 性能统计和分析...\n');
    analyzePerformance(coordinator);
    
    fprintf('\n=== 多机器人协调示例完成 ===\n');
end

function [envMap, obstacles] = createCompetitionEnvironment()
% 创建ABU2026比赛环境
    % 比赛场地尺寸 (根据ABU2026规则)
    fieldSize = [22, 11]; % 22m x 11m
    resolution = 0.05;    % 5cm分辨率
    
    envMap = EnvironmentMap(fieldSize, resolution);
    
    fprintf('   场地尺寸: %.1f x %.1f 米\n', fieldSize(1), fieldSize(2));
    
    % 添加比赛场地障碍物
    obstacles = {};
    
    % 中央分隔区
    centralBarrier = Obstacle([11, 5.5], 1.0, 'rectangle', [0.2, 8]);
    envMap.addObstacle(centralBarrier);
    obstacles{end+1} = centralBarrier;
    
    % 起始区障碍物
    startZoneObstacle1 = Obstacle([3, 2], 1.0, 'circle', 0.8);
    envMap.addObstacle(startZoneObstacle1);
    obstacles{end+1} = startZoneObstacle1;
    
    startZoneObstacle2 = Obstacle([3, 9], 1.0, 'circle', 0.8);
    envMap.addObstacle(startZoneObstacle2);
    obstacles{end+1} = startZoneObstacle2;
    
    % 目标区障碍物
    goalZoneObstacle1 = Obstacle([19, 2], 1.0, 'circle', 0.8);
    envMap.addObstacle(goalZoneObstacle1);
    obstacles{end+1} = goalZoneObstacle1;
    
    goalZoneObstacle2 = Obstacle([19, 9], 1.0, 'circle', 0.8);
    envMap.addObstacle(goalZoneObstacle2);
    obstacles{end+1} = goalZoneObstacle2;
    
    % 随机障碍物
    for i = 1:6
        x = 6 + rand() * 10; % 6-16米范围
        y = 1 + rand() * 9;  % 1-10米范围
        radius = 0.3 + rand() * 0.4; % 0.3-0.7米半径
        
        randomObstacle = Obstacle([x, y], 1.0, 'circle', radius);
        envMap.addObstacle(randomObstacle);
        obstacles{end+1} = randomObstacle;
    end
    
    fprintf('   添加了 %d 个障碍物\n', length(obstacles));
end

function robots = initializeRobots()
% 初始化机器人队伍
    robots = {};
    
    % 机器人1：遥控机器人
    robot1 = RobotState('robot_remote', [1, 3, 0]);
    robot1.setType('remote');
    robot1.setMaxSpeed(3.0);
    robot1.setMaxAngularSpeed(2.0);
    robot1.setRadius(0.25);
    robot1.setCapabilities({'manipulation', 'transport', 'communication'});
    robots{end+1} = robot1;
    
    % 机器人2：自动机器人
    robot2 = RobotState('robot_auto', [1, 8, 0]);
    robot2.setType('autonomous');
    robot2.setMaxSpeed(2.5);
    robot2.setMaxAngularSpeed(1.8);
    robot2.setRadius(0.25);
    robot2.setCapabilities({'navigation', 'sensing', 'coordination'});
    robots{end+1} = robot2;
    
    % 机器人3：辅助机器人（可选）
    robot3 = RobotState('robot_assist', [1, 5.5, 0]);
    robot3.setType('autonomous');
    robot3.setMaxSpeed(2.0);
    robot3.setMaxAngularSpeed(1.5);
    robot3.setRadius(0.2);
    robot3.setCapabilities({'support', 'monitoring', 'backup'});
    robots{end+1} = robot3;
    
    fprintf('   初始化了 %d 个机器人\n', length(robots));
    for i = 1:length(robots)
        robot = robots{i};
        fprintf('   - %s: 类型=%s, 位置=(%.1f,%.1f), 半径=%.2f米\n', ...
                robot.getId(), robot.getType(), ...
                robot.getPosition(1), robot.getPosition(2), robot.getRadius());
    end
end

function coordinator = createCoordinator(envMap, robots)
% 创建多机器人协调控制器
    coordinator = MultiRobotCoordinator();
    
    % 设置环境
    coordinator.setEnvironment(envMap);
    
    % 注册机器人
    for i = 1:length(robots)
        coordinator.addRobot(robots{i});
    end
    
    % 配置协调参数
    coordConfig = struct();
    coordConfig.communicationRange = 10.0;     % 通信范围 (米)
    coordConfig.safetyDistance = 0.8;          % 安全距离 (米)
    coordConfig.coordinationFrequency = 10;    % 协调频率 (Hz)
    coordConfig.conflictResolutionMethod = 'priority'; % 冲突解决方法
    coordConfig.formationTolerance = 0.5;      % 编队容差 (米)
    
    coordinator.setConfiguration(coordConfig);
    
    % 创建任务分配器
    taskAllocator = TaskAllocator();
    taskAllocator.setAllocationMethod('hungarian'); % 匈牙利算法
    coordinator.setTaskAllocator(taskAllocator);
    
    % 创建冲突解决器
    conflictResolver = ConflictResolver();
    conflictResolver.setResolutionStrategy('cooperative');
    coordinator.setConflictResolver(conflictResolver);
    
    % 创建编队控制器
    formationController = FormationController();
    formationController.setFormationType('line'); % 默认线性编队
    coordinator.setFormationController(formationController);
    
    fprintf('   协调控制器配置完成\n');
    fprintf('   通信范围: %.1f 米\n', coordConfig.communicationRange);
    fprintf('   安全距离: %.1f 米\n', coordConfig.safetyDistance);
end

function demonstrateRemoteAutoCoordination(coordinator, robots, envMap)
% 演示单遥控+单自动协同场景
    fprintf('   场景描述：遥控机器人执行精确操作，自动机器人提供支援\n');
    
    % 定义任务
    tasks = {};
    
    % 遥控机器人任务：精确抓取
    remoteTask = struct();
    remoteTask.id = 'precise_pickup';
    remoteTask.type = 'manipulation';
    remoteTask.position = [15, 3];
    remoteTask.priority = 'high';
    remoteTask.requiredCapabilities = {'manipulation'};
    remoteTask.assignedRobot = 'robot_remote';
    tasks{end+1} = remoteTask;
    
    % 自动机器人任务：路径清理
    autoTask = struct();
    autoTask.id = 'path_clearing';
    autoTask.type = 'navigation';
    autoTask.position = [12, 3];
    autoTask.priority = 'medium';
    autoTask.requiredCapabilities = {'navigation', 'sensing'};
    autoTask.assignedRobot = 'robot_auto';
    tasks{end+1} = autoTask;
    
    % 执行协同任务
    success = executeCoordinatedTasks(coordinator, tasks, 'remote_auto_coordination');
    
    if success
        fprintf('   单遥控+单自动协同任务执行成功\n');
    else
        fprintf('   单遥控+单自动协同任务执行失败\n');
    end
    
    % 分析协同效果
    analyzeCoordination(coordinator, 'remote_auto');
end

function demonstrateCooperativeTransport(coordinator, robots, envMap)
% 演示多机器人协同搬运场景
    fprintf('   场景描述：多机器人协同搬运大型物体\n');
    
    % 定义搬运任务
    transportTask = struct();
    transportTask.id = 'cooperative_transport';
    transportTask.type = 'transport';
    transportTask.objectSize = [2.0, 1.0]; % 物体尺寸
    transportTask.objectWeight = 50; % 物体重量 (kg)
    transportTask.pickupPosition = [8, 6];
    transportTask.deliveryPosition = [18, 6];
    transportTask.requiredRobots = 2; % 需要2个机器人
    transportTask.formationType = 'parallel'; % 并行编队
    
    % 分配搬运机器人
    transportRobots = {robots{1}, robots{2}}; % 使用前两个机器人
    
    % 设置编队控制
    formationController = coordinator.getFormationController();
    formationController.setFormationType('parallel');
    formationController.setFormationSpacing(transportTask.objectSize(2) + 0.5);
    
    % 执行搬运任务
    fprintf('   开始协同搬运...\n');
    success = executeTransportTask(coordinator, transportTask, transportRobots);
    
    if success
        fprintf('   协同搬运任务执行成功\n');
        
        % 计算搬运效率
        distance = norm(transportTask.deliveryPosition - transportTask.pickupPosition);
        fprintf('   搬运距离: %.2f 米\n', distance);
    else
        fprintf('   协同搬运任务执行失败\n');
    end
end

function demonstrateAreaCoverage(coordinator, robots, envMap)
% 演示区域覆盖场景
    fprintf('   场景描述：多机器人协同覆盖指定区域\n');
    
    % 定义覆盖区域
    coverageArea = struct();
    coverageArea.bounds = [5, 15, 2, 9]; % [xmin, xmax, ymin, ymax]
    coverageArea.resolution = 1.0; % 覆盖分辨率
    coverageArea.overlapRatio = 0.1; % 重叠比例
    
    % 计算覆盖路径
    coveragePaths = planAreaCoverage(coverageArea, robots);
    
    % 分配覆盖任务
    coverageTasks = {};
    for i = 1:length(coveragePaths)
        task = struct();
        task.id = sprintf('coverage_%d', i);
        task.type = 'coverage';
        task.path = coveragePaths{i};
        task.assignedRobot = robots{i}.getId();
        coverageTasks{end+1} = task;
    end
    
    % 执行覆盖任务
    fprintf('   开始区域覆盖...\n');
    success = executeCoordinatedTasks(coordinator, coverageTasks, 'area_coverage');
    
    if success
        fprintf('   区域覆盖任务执行成功\n');
        
        % 计算覆盖率
        coverageRate = calculateCoverageRate(coverageArea, coveragePaths);
        fprintf('   覆盖率: %.1f%%\n', coverageRate * 100);
    else
        fprintf('   区域覆盖任务执行失败\n');
    end
end

function success = executeCoordinatedTasks(coordinator, tasks, scenario)
% 执行协调任务
    success = true;
    
    try
        % 启动协调控制
        coordinator.startCoordination();
        
        % 分配任务
        for i = 1:length(tasks)
            task = tasks{i};
            coordinator.assignTask(task.assignedRobot, task);
        end
        
        % 监控任务执行
        maxIterations = 1000;
        iteration = 0;
        
        while iteration < maxIterations
            iteration = iteration + 1;
            
            % 更新协调状态
            coordinator.updateCoordination();
            
            % 检查任务完成状态
            allCompleted = true;
            for i = 1:length(tasks)
                task = tasks{i};
                status = coordinator.getTaskStatus(task.id);
                if ~strcmp(status, 'completed')
                    allCompleted = false;
                    break;
                end
            end
            
            if allCompleted
                fprintf('   所有任务在第 %d 次迭代后完成\n', iteration);
                break;
            end
            
            % 检查冲突
            conflicts = coordinator.detectConflicts();
            if ~isempty(conflicts)
                fprintf('   检测到 %d 个冲突，正在解决...\n', length(conflicts));
                coordinator.resolveConflicts(conflicts);
            end
            
            % 模拟时间步进
            pause(0.01);
        end
        
        if iteration >= maxIterations
            fprintf('   任务执行超时\n');
            success = false;
        end
        
        % 停止协调控制
        coordinator.stopCoordination();
        
    catch ME
        fprintf('   任务执行过程中发生错误: %s\n', ME.message);
        success = false;
    end
end

function success = executeTransportTask(coordinator, task, robots)
% 执行搬运任务
    success = true;
    
    try
        % 移动到拾取位置
        fprintf('     移动到拾取位置...\n');
        for i = 1:length(robots)
            robot = robots{i};
            pickupPos = task.pickupPosition + [(i-1)*0.6, 0]; % 错开位置
            
            % 规划路径到拾取位置
            currentPos = robot.getPosition();
            path = planPath(currentPos(1:2), pickupPos);
            
            if isempty(path)
                fprintf('     机器人 %s 无法到达拾取位置\n', robot.getId());
                success = false;
                return;
            end
            
            % 执行路径
            executePathForRobot(robot, path);
        end
        
        % 协调抓取
        fprintf('     协调抓取物体...\n');
        pause(2); % 模拟抓取时间
        
        % 编队移动到交付位置
        fprintf('     编队移动到交付位置...\n');
        formationController = coordinator.getFormationController();
        
        % 计算编队路径
        formationPath = formationController.planFormationPath(...
            task.pickupPosition, task.deliveryPosition, robots);
        
        if isempty(formationPath)
            fprintf('     编队路径规划失败\n');
            success = false;
            return;
        end
        
        % 执行编队移动
        executeFormationMovement(robots, formationPath);
        
        % 协调放置
        fprintf('     协调放置物体...\n');
        pause(1); % 模拟放置时间
        
        fprintf('     搬运任务完成\n');
        
    catch ME
        fprintf('     搬运任务执行错误: %s\n', ME.message);
        success = false;
    end
end

function coveragePaths = planAreaCoverage(area, robots)
% 规划区域覆盖路径
    coveragePaths = {};
    
    % 计算覆盖区域
    xRange = area.bounds(2) - area.bounds(1);
    yRange = area.bounds(4) - area.bounds(3);
    
    % 为每个机器人分配子区域
    numRobots = length(robots);
    subAreaWidth = xRange / numRobots;
    
    for i = 1:numRobots
        % 计算子区域边界
        xStart = area.bounds(1) + (i-1) * subAreaWidth;
        xEnd = area.bounds(1) + i * subAreaWidth;
        
        % 生成覆盖路径（蛇形路径）
        path = generateSnakePath([xStart, xEnd, area.bounds(3), area.bounds(4)], area.resolution);
        coveragePaths{end+1} = path;
    end
end

function path = generateSnakePath(bounds, resolution)
% 生成蛇形覆盖路径
    path = [];
    
    x = bounds(1);
    y = bounds(3);
    direction = 1; % 1: 向上, -1: 向下
    
    while x <= bounds(2)
        if direction == 1
            % 向上移动
            while y <= bounds(4)
                path = [path; x, y];
                y = y + resolution;
            end
            y = bounds(4);
        else
            % 向下移动
            while y >= bounds(3)
                path = [path; x, y];
                y = y - resolution;
            end
            y = bounds(3);
        end
        
        % 移动到下一列
        x = x + resolution;
        direction = -direction;
    end
end

function analyzeCoordination(coordinator, scenario)
% 分析协调效果
    fprintf('   协调效果分析:\n');
    
    % 获取协调统计信息
    stats = coordinator.getCoordinationStatistics();
    
    fprintf('     通信次数: %d\n', stats.communicationCount);
    fprintf('     冲突次数: %d\n', stats.conflictCount);
    fprintf('     冲突解决时间: %.2f 秒\n', stats.conflictResolutionTime);
    fprintf('     任务完成率: %.1f%%\n', stats.taskCompletionRate * 100);
    fprintf('     平均执行时间: %.2f 秒\n', stats.averageExecutionTime);
end

function analyzePerformance(coordinator)
% 性能统计和分析
    fprintf('   系统性能统计:\n');
    
    % 获取性能指标
    performance = coordinator.getPerformanceMetrics();
    
    fprintf('     总任务数: %d\n', performance.totalTasks);
    fprintf('     成功任务数: %d\n', performance.successfulTasks);
    fprintf('     失败任务数: %d\n', performance.failedTasks);
    fprintf('     成功率: %.1f%%\n', performance.successRate * 100);
    fprintf('     平均任务时间: %.2f 秒\n', performance.averageTaskTime);
    fprintf('     系统效率: %.1f%%\n', performance.systemEfficiency * 100);
    
    % 机器人个体性能
    fprintf('\n   机器人个体性能:\n');
    robotPerformance = performance.robotPerformance;
    for i = 1:length(robotPerformance)
        robot = robotPerformance{i};
        fprintf('     %s: 任务数=%d, 成功率=%.1f%%, 平均速度=%.2f m/s\n', ...
                robot.id, robot.taskCount, robot.successRate * 100, robot.averageSpeed);
    end
end

% 辅助函数
function path = planPath(start, goal)
% 简化的路径规划函数
    path = [start; goal]; % 简单直线路径
end

function executePathForRobot(robot, path)
% 为机器人执行路径
    for i = 1:size(path, 1)
        newPos = [path(i, 1), path(i, 2), 0];
        robot.updatePosition(newPos);
        pause(0.1); % 模拟移动时间
    end
end

function executeFormationMovement(robots, formationPath)
% 执行编队移动
    for i = 1:size(formationPath, 1)
        for j = 1:length(robots)
            robot = robots{j};
            offset = [(j-1)*0.6, 0]; % 编队偏移
            newPos = [formationPath(i, 1) + offset(1), formationPath(i, 2) + offset(2), 0];
            robot.updatePosition(newPos);
        end
        pause(0.1);
    end
end

function rate = calculateCoverageRate(area, paths)
% 计算覆盖率
    totalArea = (area.bounds(2) - area.bounds(1)) * (area.bounds(4) - area.bounds(3));
    coveredArea = 0;
    
    for i = 1:length(paths)
        path = paths{i};
        pathLength = 0;
        for j = 2:size(path, 1)
            pathLength = pathLength + norm(path(j, :) - path(j-1, :));
        end
        coveredArea = coveredArea + pathLength * area.resolution;
    end
    
    rate = min(coveredArea / totalArea, 1.0);
end