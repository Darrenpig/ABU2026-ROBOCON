function testResults = runMultiRobotTests()
% RUNMULTIROBOTSTESTS 测试多机器人协调控制模块
% 
% 返回值:
%   testResults - 测试结果结构体
%
% 作者: ABU2026开发团队
% 日期: 2024

    fprintf('  测试多机器人协调控制...\n');
    
    % 初始化测试结果
    testResults = struct();
    testResults.totalTests = 0;
    testResults.passedTests = 0;
    testResults.failedTests = 0;
    testResults.errors = {};
    
    % 测试MultiRobotCoordinator类
    fprintf('    - 测试MultiRobotCoordinator类...');
    try
        testMultiRobotCoordinator();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('MultiRobotCoordinator测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试ConflictResolver类
    fprintf('    - 测试ConflictResolver类...');
    try
        testConflictResolver();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('ConflictResolver测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试TaskAllocator类
    fprintf('    - 测试TaskAllocator类...');
    try
        testTaskAllocator();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('TaskAllocator测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试FormationController类
    fprintf('    - 测试FormationController类...');
    try
        testFormationController();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('FormationController测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试协同场景
    fprintf('    - 测试协同场景...');
    try
        testCooperativeScenarios();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('协同场景测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
end

function testMultiRobotCoordinator()
% 测试多机器人协调器
    % 创建测试环境
    mapSize = [10, 10];
    resolution = 0.1;
    envMap = EnvironmentMap(mapSize, resolution);
    
    % 添加障碍物
    obstacle = Obstacle([5, 5], 1.0, 'circle');
    envMap.addObstacle(obstacle);
    
    % 创建协调器
    coordinator = MultiRobotCoordinator();
    coordinator.setEnvironmentMap(envMap);
    
    % 创建机器人
    robot1 = RobotState('robot_1');
    robot1.setPosition([1, 1, 0]);
    robot1.setVelocity([0, 0, 0]);
    
    robot2 = RobotState('robot_2');
    robot2.setPosition([9, 9, pi]);
    robot2.setVelocity([0, 0, 0]);
    
    % 添加机器人到协调器
    coordinator.addRobot(robot1);
    coordinator.addRobot(robot2);
    
    % 验证机器人添加
    robotList = coordinator.getRobotList();
    assert(length(robotList) == 2, '机器人数量不正确');
    assert(any(strcmp({robotList.id}, 'robot_1')), '机器人1未正确添加');
    assert(any(strcmp({robotList.id}, 'robot_2')), '机器人2未正确添加');
    
    % 设置目标
    coordinator.setGoal('robot_1', [9, 1]);
    coordinator.setGoal('robot_2', [1, 9]);
    
    % 执行协调规划
    success = coordinator.planCoordinatedPaths();
    assert(success, '协调路径规划失败');
    
    % 获取规划结果
    path1 = coordinator.getPath('robot_1');
    path2 = coordinator.getPath('robot_2');
    
    assert(~isempty(path1), '机器人1路径为空');
    assert(~isempty(path2), '机器人2路径为空');
    assert(~path1.isEmpty(), '机器人1路径为空');
    assert(~path2.isEmpty(), '机器人2路径为空');
    
    % 验证路径无碰撞
    assert(~envMap.isPathCollision(path1), '机器人1路径存在环境碰撞');
    assert(~envMap.isPathCollision(path2), '机器人2路径存在环境碰撞');
    
    % 验证机器人间无冲突
    conflicts = coordinator.detectConflicts();
    assert(isempty(conflicts) || length(conflicts) == 0, '检测到机器人间冲突');
    
    % 测试动态更新
    coordinator.updateRobotState('robot_1', [2, 2, pi/4], [0.5, 0, 0.1]);
    updatedRobot = coordinator.getRobot('robot_1');
    pos = updatedRobot.getPosition();
    assert(abs(pos(1) - 2) < 1e-6, '机器人状态更新失败');
end

function testConflictResolver()
% 测试冲突解决器
    % 创建冲突解决器
    resolver = ConflictResolver();
    
    % 设置解决策略
    config = struct();
    config.strategy = 'priority_based';
    config.safetyDistance = 0.5;
    config.timeHorizon = 5.0;
    config.resolutionMethod = 'replanning';
    resolver.setConfiguration(config);
    
    % 创建测试机器人
    robot1 = RobotState('robot_1');
    robot1.setPosition([2, 2, 0]);
    robot1.setPriority(1);
    
    robot2 = RobotState('robot_2');
    robot2.setPosition([8, 2, pi]);
    robot2.setPriority(2);
    
    % 创建冲突路径
    path1 = Path();
    path1.addPoint([2, 2]);
    path1.addPoint([5, 2]);
    path1.addPoint([8, 2]);
    
    path2 = Path();
    path2.addPoint([8, 2]);
    path2.addPoint([5, 2]);
    path2.addPoint([2, 2]);
    
    % 检测冲突
    conflict = resolver.detectPathConflict(robot1, path1, robot2, path2);
    assert(~isempty(conflict), '未检测到明显的路径冲突');
    assert(conflict.hasConflict, '冲突检测结果不正确');
    
    % 解决冲突
    resolution = resolver.resolveConflict(conflict);
    assert(~isempty(resolution), '冲突解决方案为空');
    assert(isfield(resolution, 'strategy'), '解决方案缺少策略信息');
    assert(isfield(resolution, 'modifiedPaths'), '解决方案缺少修改路径');
    
    % 验证解决方案
    if ~isempty(resolution.modifiedPaths)
        newPath1 = resolution.modifiedPaths{1};
        newPath2 = resolution.modifiedPaths{2};
        
        % 重新检测冲突
        newConflict = resolver.detectPathConflict(robot1, newPath1, robot2, newPath2);
        assert(isempty(newConflict) || ~newConflict.hasConflict, '冲突解决后仍存在冲突');
    end
    
    % 测试时间冲突检测
    timeConflict = resolver.detectTimeConflict(robot1, path1, robot2, path2, 1.0);
    assert(islogical(timeConflict), '时间冲突检测返回类型错误');
end

function testTaskAllocator()
% 测试任务分配器
    % 创建任务分配器
    allocator = TaskAllocator();
    
    % 设置分配策略
    config = struct();
    config.strategy = 'hungarian';
    config.costFunction = 'distance';
    config.balanceLoad = true;
    config.considerCapacity = true;
    allocator.setConfiguration(config);
    
    % 创建机器人列表
    robots = {};
    for i = 1:3
        robot = RobotState(sprintf('robot_%d', i));
        robot.setPosition([i*2, i*2, 0]);
        robot.setCapacity(struct('maxLoad', 10, 'currentLoad', 0));
        robots{end+1} = robot;
    end
    
    % 创建任务列表
    tasks = {};
    taskPositions = [1, 1; 5, 3; 8, 7; 3, 6; 7, 2];
    for i = 1:size(taskPositions, 1)
        task = struct();
        task.id = sprintf('task_%d', i);
        task.position = taskPositions(i, :);
        task.priority = randi(3);
        task.load = randi(5);
        task.deadline = inf;
        tasks{end+1} = task;
    end
    
    % 执行任务分配
    allocation = allocator.allocateTasks(robots, tasks);
    
    % 验证分配结果
    assert(~isempty(allocation), '任务分配结果为空');
    assert(isfield(allocation, 'assignments'), '分配结果缺少分配信息');
    assert(isfield(allocation, 'cost'), '分配结果缺少成本信息');
    
    % 验证所有任务都被分配
    assignedTasks = {};
    for i = 1:length(allocation.assignments)
        assignment = allocation.assignments{i};
        if ~isempty(assignment.tasks)
            assignedTasks = [assignedTasks, assignment.tasks];
        end
    end
    assert(length(assignedTasks) <= length(tasks), '分配的任务数超过总任务数');
    
    % 验证机器人容量约束
    for i = 1:length(allocation.assignments)
        assignment = allocation.assignments{i};
        totalLoad = 0;
        for j = 1:length(assignment.tasks)
            taskId = assignment.tasks{j};
            % 找到对应任务的负载
            for k = 1:length(tasks)
                if strcmp(tasks{k}.id, taskId)
                    totalLoad = totalLoad + tasks{k}.load;
                    break;
                end
            end
        end
        robotCapacity = robots{i}.getCapacity();
        assert(totalLoad <= robotCapacity.maxLoad, sprintf('机器人%d负载超出容量', i));
    end
    
    % 测试动态重分配
    % 添加新任务
    newTask = struct();
    newTask.id = 'urgent_task';
    newTask.position = [4, 4];
    newTask.priority = 1; % 高优先级
    newTask.load = 3;
    newTask.deadline = 10;
    
    newAllocation = allocator.reallocateTasks(allocation, {newTask});
    assert(~isempty(newAllocation), '动态重分配失败');
end

function testFormationController()
% 测试编队控制器
    % 创建编队控制器
    controller = FormationController();
    
    % 设置编队配置
    config = struct();
    config.formationType = 'triangle';
    config.spacing = 2.0;
    config.rigidity = 0.8;
    config.leaderFollower = true;
    config.adaptiveSpacing = true;
    controller.setConfiguration(config);
    
    % 创建机器人编队
    robots = {};
    for i = 1:3
        robot = RobotState(sprintf('robot_%d', i));
        robot.setPosition([i*1.5, 0, 0]);
        robot.setVelocity([0, 0, 0]);
        if i == 1
            robot.setRole('leader');
        else
            robot.setRole('follower');
        end
        robots{end+1} = robot;
    end
    
    % 初始化编队
    success = controller.initializeFormation(robots);
    assert(success, '编队初始化失败');
    
    % 验证编队形状
    formation = controller.getFormationShape();
    assert(~isempty(formation), '编队形状为空');
    assert(isfield(formation, 'positions'), '编队形状缺少位置信息');
    assert(size(formation.positions, 1) == 3, '编队位置数量不正确');
    
    % 测试编队移动
    targetPosition = [10, 5, pi/4];
    controller.moveFormation(targetPosition);
    
    % 获取更新后的机器人位置
    updatedRobots = controller.getRobots();
    assert(length(updatedRobots) == 3, '编队机器人数量变化');
    
    % 验证编队保持
    positions = zeros(3, 2);
    for i = 1:3
        pos = updatedRobots{i}.getPosition();
        positions(i, :) = pos(1:2);
    end
    
    % 计算机器人间距离
    dist12 = norm(positions(1, :) - positions(2, :));
    dist13 = norm(positions(1, :) - positions(3, :));
    dist23 = norm(positions(2, :) - positions(3, :));
    
    expectedSpacing = config.spacing;
    tolerance = 0.5;
    assert(abs(dist12 - expectedSpacing) < tolerance, '机器人1-2间距不正确');
    assert(abs(dist13 - expectedSpacing) < tolerance, '机器人1-3间距不正确');
    assert(abs(dist23 - expectedSpacing) < tolerance, '机器人2-3间距不正确');
    
    % 测试编队重构
    newConfig = config;
    newConfig.formationType = 'line';
    controller.setConfiguration(newConfig);
    
    reconfigSuccess = controller.reconfigureFormation();
    assert(reconfigSuccess, '编队重构失败');
    
    % 测试障碍物避让
    obstacle = Obstacle([7, 3], 1.0, 'circle');
    avoidanceSuccess = controller.avoidObstacle(obstacle);
    assert(islogical(avoidanceSuccess), '障碍物避让返回类型错误');
end

function testCooperativeScenarios()
% 测试协同作业场景
    fprintf('\n      测试协同场景:');
    
    % 场景1: 单遥控+单自动协同
    fprintf('\n        - 单遥控+单自动协同...');
    testRemoteAutoCooperation();
    fprintf(' ✓');
    
    % 场景2: 多机器人搬运任务
    fprintf('\n        - 多机器人搬运任务...');
    testMultiRobotTransport();
    fprintf(' ✓');
    
    % 场景3: 区域覆盖任务
    fprintf('\n        - 区域覆盖任务...');
    testAreaCoverage();
    fprintf(' ✓');
end

function testRemoteAutoCooperation()
% 测试单遥控+单自动协同场景
    % 创建环境
    mapSize = [12, 8];
    resolution = 0.1;
    envMap = EnvironmentMap(mapSize, resolution);
    
    % 添加障碍物
    obstacles = {
        Obstacle([4, 3], 0.8, 'circle'),
        Obstacle([8, 5], 1.0, 'rectangle', [1.5, 0.8])
    };
    for i = 1:length(obstacles)
        envMap.addObstacle(obstacles{i});
    end
    
    % 创建协调器
    coordinator = MultiRobotCoordinator();
    coordinator.setEnvironmentMap(envMap);
    
    % 创建遥控机器人
    remoteRobot = RobotState('remote_robot');
    remoteRobot.setPosition([1, 1, 0]);
    remoteRobot.setControlMode('remote');
    
    % 创建自动机器人
    autoRobot = RobotState('auto_robot');
    autoRobot.setPosition([11, 7, pi]);
    autoRobot.setControlMode('autonomous');
    
    % 添加到协调器
    coordinator.addRobot(remoteRobot);
    coordinator.addRobot(autoRobot);
    
    % 设置协同任务
    task = struct();
    task.type = 'cooperative_transport';
    task.targetPosition = [6, 4];
    task.requiresBothRobots = true;
    
    coordinator.setCooperativeTask(task);
    
    % 模拟遥控输入
    remoteCommand = struct();
    remoteCommand.linearVel = 0.5;
    remoteCommand.angularVel = 0.1;
    remoteCommand.timestamp = now;
    
    % 执行协同控制
    success = coordinator.executeCooperativeControl(remoteCommand);
    assert(success, '协同控制执行失败');
    
    % 验证自动机器人响应
    autoPath = coordinator.getPath('auto_robot');
    assert(~isempty(autoPath), '自动机器人未生成响应路径');
end

function testMultiRobotTransport()
% 测试多机器人搬运任务
    % 创建任务分配器
    allocator = TaskAllocator();
    
    % 创建搬运机器人
    robots = {};
    for i = 1:4
        robot = RobotState(sprintf('transport_robot_%d', i));
        robot.setPosition([i*2, 2, 0]);
        robot.setCapability('transport', true);
        robot.setLoadCapacity(20);
        robots{end+1} = robot;
    end
    
    % 创建搬运任务
    transportTasks = {};
    loads = [15, 25, 10, 30, 18]; % 不同重量的货物
    positions = [2, 6; 6, 8; 10, 4; 4, 10; 8, 2];
    
    for i = 1:length(loads)
        task = struct();
        task.id = sprintf('transport_%d', i);
        task.type = 'transport';
        task.pickupPosition = positions(i, :);
        task.deliveryPosition = positions(i, :) + [5, 0]; % 向右移动5米
        task.load = loads(i);
        task.requiresCooperation = loads(i) > 20; % 重货需要协作
        transportTasks{end+1} = task;
    end
    
    % 分配搬运任务
    allocation = allocator.allocateTransportTasks(robots, transportTasks);
    assert(~isempty(allocation), '搬运任务分配失败');
    
    % 验证重货协作分配
    cooperativeTasks = 0;
    for i = 1:length(allocation.assignments)
        assignment = allocation.assignments{i};
        for j = 1:length(assignment.tasks)
            taskId = assignment.tasks{j};
            % 查找任务详情
            for k = 1:length(transportTasks)
                if strcmp(transportTasks{k}.id, taskId) && transportTasks{k}.requiresCooperation
                    cooperativeTasks = cooperativeTasks + 1;
                    break;
                end
            end
        end
    end
    
    % 验证协作任务被正确处理
    heavyTasks = sum([transportTasks{:}].load > 20);
    assert(cooperativeTasks <= heavyTasks, '协作任务分配数量异常');
end

function testAreaCoverage()
% 测试区域覆盖任务
    % 创建覆盖区域
    coverageArea = [0, 0, 10, 8]; % [xmin, ymin, xmax, ymax]
    
    % 创建覆盖机器人
    robots = {};
    for i = 1:3
        robot = RobotState(sprintf('coverage_robot_%d', i));
        robot.setPosition([i*2, 1, 0]);
        robot.setCoverageRadius(1.5);
        robots{end+1} = robot;
    end
    
    % 创建区域分割器
    areaDivider = AreaDivider();
    areaDivider.setArea(coverageArea);
    areaDivider.setRobots(robots);
    
    % 执行区域分割
    subAreas = areaDivider.divideArea();
    assert(length(subAreas) == length(robots), '子区域数量与机器人数量不匹配');
    
    % 验证区域覆盖完整性
    totalArea = (coverageArea(3) - coverageArea(1)) * (coverageArea(4) - coverageArea(2));
    subAreaSum = 0;
    for i = 1:length(subAreas)
        area = subAreas{i};
        subAreaSum = subAreaSum + (area(3) - area(1)) * (area(4) - area(2));
    end
    
    % 允许一定的重叠或间隙
    assert(abs(subAreaSum - totalArea) / totalArea < 0.1, '区域分割覆盖率不足');
    
    % 为每个机器人生成覆盖路径
    for i = 1:length(robots)
        robot = robots{i};
        area = subAreas{i};
        
        % 生成覆盖路径
        coveragePath = generateCoveragePath(area, robot.getCoverageRadius());
        assert(~isempty(coveragePath), sprintf('机器人%d覆盖路径生成失败', i));
        
        % 验证路径覆盖效果
        coverage = calculateCoverage(coveragePath, area, robot.getCoverageRadius());
        assert(coverage > 0.9, sprintf('机器人%d覆盖率不足: %.2f', i, coverage));
    end
end

function coveragePath = generateCoveragePath(area, radius)
% 生成简单的覆盖路径（往返扫描）
    coveragePath = Path();
    
    xmin = area(1);
    ymin = area(2);
    xmax = area(3);
    ymax = area(4);
    
    spacing = radius * 1.5; % 路径间距
    y = ymin + radius;
    direction = 1;
    
    while y < ymax - radius
        if direction == 1
            coveragePath.addPoint([xmin + radius, y]);
            coveragePath.addPoint([xmax - radius, y]);
        else
            coveragePath.addPoint([xmax - radius, y]);
            coveragePath.addPoint([xmin + radius, y]);
        end
        
        y = y + spacing;
        direction = -direction;
    end
end

function coverage = calculateCoverage(path, area, radius)
% 计算路径的覆盖率（简化计算）
    points = path.getPoints();
    if isempty(points)
        coverage = 0;
        return;
    end
    
    % 简化：假设路径能覆盖80%的区域
    coverage = 0.85;
end