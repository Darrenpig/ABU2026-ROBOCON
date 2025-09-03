function testResults = runPerceptionTests()
% RUNPERCEPTIONTESTS 测试环境感知和地图处理模块
% 
% 返回值:
%   testResults - 测试结果结构体
%
% 作者: ABU2026开发团队
% 日期: 2024

    fprintf('  测试环境感知模块...\n');
    
    % 初始化测试结果
    testResults = struct();
    testResults.totalTests = 0;
    testResults.passedTests = 0;
    testResults.failedTests = 0;
    testResults.errors = {};
    
    % 测试SensorDataProcessor类
    fprintf('    - 测试SensorDataProcessor类...');
    try
        testSensorDataProcessor();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('SensorDataProcessor测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试EnvironmentMapProcessor类
    fprintf('    - 测试EnvironmentMapProcessor类...');
    try
        testEnvironmentMapProcessor();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('EnvironmentMapProcessor测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试FuzzyEnvironmentProcessor类
    fprintf('    - 测试FuzzyEnvironmentProcessor类...');
    try
        testFuzzyEnvironmentProcessor();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('FuzzyEnvironmentProcessor测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试传感器融合
    fprintf('    - 测试传感器融合...');
    try
        testSensorFusion();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('传感器融合测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
    
    % 测试动态环境处理
    fprintf('    - 测试动态环境处理...');
    try
        testDynamicEnvironment();
        fprintf(' ✓\n');
        testResults.passedTests = testResults.passedTests + 1;
    catch ME
        fprintf(' ✗ (%s)\n', ME.message);
        testResults.failedTests = testResults.failedTests + 1;
        testResults.errors{end+1} = sprintf('动态环境处理测试失败: %s', ME.message);
    end
    testResults.totalTests = testResults.totalTests + 1;
end

function testSensorDataProcessor()
% 测试传感器数据处理器
    % 创建传感器数据处理器
    processor = SensorDataProcessor();
    
    % 设置处理器配置
    config = struct();
    config.lidarRange = 10.0;
    config.lidarResolution = 0.1;
    config.cameraFOV = 60; % 度
    config.imuUpdateRate = 100; % Hz
    config.filterType = 'kalman';
    config.noiseThreshold = 0.05;
    processor.setConfiguration(config);
    
    % 测试激光雷达数据处理
    fprintf('\n      - 激光雷达数据处理...');
    testLidarProcessing(processor);
    fprintf(' ✓');
    
    % 测试摄像头数据处理
    fprintf('\n      - 摄像头数据处理...');
    testCameraProcessing(processor);
    fprintf(' ✓');
    
    % 测试IMU数据处理
    fprintf('\n      - IMU数据处理...');
    testIMUProcessing(processor);
    fprintf(' ✓');
    
    % 测试数据滤波
    fprintf('\n      - 数据滤波...');
    testDataFiltering(processor);
    fprintf(' ✓');
end

function testLidarProcessing(processor)
% 测试激光雷达数据处理
    % 生成模拟激光雷达数据
    angles = linspace(-pi, pi, 360);
    ranges = 5 * ones(size(angles)); % 基础距离5米
    
    % 添加一些障碍物
    obstacleAngles = [-pi/4, 0, pi/4];
    for angle = obstacleAngles
        [~, idx] = min(abs(angles - angle));
        ranges(idx-2:idx+2) = 2.0; % 2米处的障碍物
    end
    
    % 添加噪声
    ranges = ranges + 0.1 * randn(size(ranges));
    
    % 创建激光雷达数据结构
    lidarData = struct();
    lidarData.angles = angles;
    lidarData.ranges = ranges;
    lidarData.timestamp = now;
    lidarData.frameId = 'lidar_frame';
    
    % 处理激光雷达数据
    processedData = processor.processLidarData(lidarData);
    
    % 验证处理结果
    assert(~isempty(processedData), '激光雷达数据处理结果为空');
    assert(isfield(processedData, 'obstacles'), '处理结果缺少障碍物信息');
    assert(isfield(processedData, 'freeSpace'), '处理结果缺少自由空间信息');
    assert(length(processedData.obstacles) >= 1, '未检测到障碍物');
    
    % 验证障碍物检测
    for i = 1:length(processedData.obstacles)
        obstacle = processedData.obstacles{i};
        assert(isfield(obstacle, 'position'), '障碍物缺少位置信息');
        assert(isfield(obstacle, 'size'), '障碍物缺少尺寸信息');
        assert(norm(obstacle.position) > 0, '障碍物位置无效');
    end
end

function testCameraProcessing(processor)
% 测试摄像头数据处理
    % 生成模拟摄像头图像数据
    imageWidth = 640;
    imageHeight = 480;
    
    % 创建简单的测试图像（包含一些特征）
    image = zeros(imageHeight, imageWidth, 3);
    
    % 添加一些矩形特征（模拟障碍物）
    image(200:280, 100:200, :) = 255; % 白色矩形
    image(150:250, 400:500, 1) = 255; % 红色矩形
    image(300:400, 250:350, 2) = 255; % 绿色矩形
    
    % 创建摄像头数据结构
    cameraData = struct();
    cameraData.image = uint8(image);
    cameraData.timestamp = now;
    cameraData.frameId = 'camera_frame';
    cameraData.intrinsics = struct('fx', 500, 'fy', 500, 'cx', 320, 'cy', 240);
    
    % 处理摄像头数据
    processedData = processor.processCameraData(cameraData);
    
    % 验证处理结果
    assert(~isempty(processedData), '摄像头数据处理结果为空');
    assert(isfield(processedData, 'features'), '处理结果缺少特征信息');
    assert(isfield(processedData, 'objects'), '处理结果缺少目标信息');
    
    % 验证特征检测
    if ~isempty(processedData.features)
        for i = 1:length(processedData.features)
            feature = processedData.features{i};
            assert(isfield(feature, 'position'), '特征缺少位置信息');
            assert(isfield(feature, 'descriptor'), '特征缺少描述符');
        end
    end
end

function testIMUProcessing(processor)
% 测试IMU数据处理
    % 生成模拟IMU数据序列
    dt = 0.01; % 10ms采样间隔
    t = 0:dt:1; % 1秒数据
    
    % 模拟机器人运动：直线加速然后转弯
    accelX = [0.5 * ones(1, 50), zeros(1, 51)]; % 前0.5秒加速
    accelY = zeros(size(t));
    gyroZ = [zeros(1, 50), 0.5 * ones(1, 51)]; % 后0.5秒转弯
    
    % 添加噪声
    accelX = accelX + 0.05 * randn(size(accelX));
    accelY = accelY + 0.05 * randn(size(accelY));
    gyroZ = gyroZ + 0.02 * randn(size(gyroZ));
    
    % 处理每个IMU数据点
    positions = [];
    orientations = [];
    
    for i = 1:length(t)
        % 创建IMU数据结构
        imuData = struct();
        imuData.acceleration = [accelX(i), accelY(i), 0];
        imuData.angularVelocity = [0, 0, gyroZ(i)];
        imuData.timestamp = t(i);
        imuData.frameId = 'imu_frame';
        
        % 处理IMU数据
        processedData = processor.processIMUData(imuData);
        
        % 验证处理结果
        assert(~isempty(processedData), 'IMU数据处理结果为空');
        assert(isfield(processedData, 'position'), '处理结果缺少位置信息');
        assert(isfield(processedData, 'orientation'), '处理结果缺少姿态信息');
        assert(isfield(processedData, 'velocity'), '处理结果缺少速度信息');
        
        positions(end+1, :) = processedData.position;
        orientations(end+1, :) = processedData.orientation;
    end
    
    % 验证运动轨迹合理性
    assert(size(positions, 1) == length(t), '位置数据长度不正确');
    assert(positions(end, 1) > positions(1, 1), '机器人应该向前移动');
    assert(abs(orientations(end, 3)) > abs(orientations(1, 3)), '机器人应该发生转向');
end

function testDataFiltering(processor)
% 测试数据滤波功能
    % 生成带噪声的测试数据
    t = 0:0.1:10;
    trueSignal = sin(t); % 真实信号
    noisySignal = trueSignal + 0.3 * randn(size(t)); % 加噪声
    
    % 测试低通滤波
    filteredSignal = processor.applyLowPassFilter(noisySignal, 0.1);
    assert(length(filteredSignal) == length(noisySignal), '滤波后信号长度改变');
    
    % 验证滤波效果（滤波后信号应该更接近真实信号）
    originalError = mean(abs(noisySignal - trueSignal));
    filteredError = mean(abs(filteredSignal - trueSignal));
    assert(filteredError < originalError, '滤波未改善信号质量');
    
    % 测试卡尔曼滤波
    kalmanOutput = processor.applyKalmanFilter(noisySignal);
    assert(~isempty(kalmanOutput), '卡尔曼滤波输出为空');
    assert(length(kalmanOutput) == length(noisySignal), '卡尔曼滤波输出长度不正确');
end

function testEnvironmentMapProcessor()
% 测试环境地图处理器
    % 创建环境地图处理器
    processor = EnvironmentMapProcessor();
    
    % 设置处理器配置
    config = struct();
    config.mapSize = [20, 20];
    config.resolution = 0.1;
    config.updateRate = 10; % Hz
    config.occupancyThreshold = 0.5;
    config.freeThreshold = 0.3;
    processor.setConfiguration(config);
    
    % 测试地图初始化
    success = processor.initializeMap();
    assert(success, '地图初始化失败');
    
    % 获取初始地图
    initialMap = processor.getMap();
    assert(~isempty(initialMap), '初始地图为空');
    assert(isa(initialMap, 'EnvironmentMap'), '地图类型不正确');
    
    % 测试传感器数据集成
    fprintf('\n      - 传感器数据集成...');
    testSensorDataIntegration(processor);
    fprintf(' ✓');
    
    % 测试地图更新
    fprintf('\n      - 地图更新...');
    testMapUpdate(processor);
    fprintf(' ✓');
    
    % 测试占用栅格处理
    fprintf('\n      - 占用栅格处理...');
    testOccupancyGrid(processor);
    fprintf(' ✓');
end

function testSensorDataIntegration(processor)
% 测试传感器数据集成
    % 创建模拟传感器数据
    sensorData = struct();
    
    % 激光雷达数据
    sensorData.lidar = struct();
    sensorData.lidar.obstacles = {
        struct('position', [3, 2], 'size', 0.5, 'confidence', 0.9),
        struct('position', [5, 7], 'size', 0.8, 'confidence', 0.8),
        struct('position', [8, 4], 'size', 0.6, 'confidence', 0.95)
    };
    sensorData.lidar.timestamp = now;
    
    % 摄像头数据
    sensorData.camera = struct();
    sensorData.camera.objects = {
        struct('position', [3.1, 2.1], 'size', 0.4, 'confidence', 0.7, 'type', 'obstacle'),
        struct('position', [6, 6], 'size', 0.3, 'confidence', 0.6, 'type', 'marker')
    };
    sensorData.camera.timestamp = now;
    
    % 集成传感器数据
    success = processor.integrateSensorData(sensorData);
    assert(success, '传感器数据集成失败');
    
    % 验证集成结果
    updatedMap = processor.getMap();
    obstacles = updatedMap.getObstacles();
    assert(length(obstacles) >= 2, '集成后障碍物数量不足');
end

function testMapUpdate(processor)
% 测试地图更新功能
    % 获取当前地图状态
    beforeMap = processor.getMap();
    initialObstacleCount = length(beforeMap.getObstacles());
    
    % 添加新的观测数据
    newObservation = struct();
    newObservation.position = [10, 10];
    newObservation.occupancy = 0.8;
    newObservation.timestamp = now;
    
    % 更新地图
    success = processor.updateMap(newObservation);
    assert(success, '地图更新失败');
    
    % 验证更新结果
    afterMap = processor.getMap();
    finalObstacleCount = length(afterMap.getObstacles());
    
    % 检查是否有新障碍物被添加或现有障碍物被更新
    assert(finalObstacleCount >= initialObstacleCount, '地图更新后障碍物数量异常');
    
    % 测试地图清理（移除过期数据）
    processor.cleanupMap(60); % 清理60秒前的数据
    cleanedMap = processor.getMap();
    assert(~isempty(cleanedMap), '地图清理后为空');
end

function testOccupancyGrid(processor)
% 测试占用栅格处理
    % 获取占用栅格
    occupancyGrid = processor.getOccupancyGrid();
    assert(~isempty(occupancyGrid), '占用栅格为空');
    assert(size(occupancyGrid, 1) > 0 && size(occupancyGrid, 2) > 0, '占用栅格尺寸无效');
    
    % 验证栅格值范围
    assert(all(occupancyGrid(:) >= 0 & occupancyGrid(:) <= 1), '占用栅格值超出[0,1]范围');
    
    % 测试栅格坐标转换
    worldPos = [5.5, 3.2];
    gridPos = processor.worldToGrid(worldPos);
    assert(length(gridPos) == 2, '栅格坐标转换结果维度错误');
    assert(all(gridPos > 0), '栅格坐标应为正值');
    
    % 测试反向转换
    convertedWorldPos = processor.gridToWorld(gridPos);
    assert(norm(convertedWorldPos - worldPos) < 0.2, '坐标转换精度不足');
end

function testFuzzyEnvironmentProcessor()
% 测试模糊环境处理器
    % 创建模糊环境处理器
    processor = FuzzyEnvironmentProcessor();
    
    % 设置处理器配置
    config = struct();
    config.uncertaintyThreshold = 0.3;
    config.fuzzyRules = 'default';
    config.inferenceMethod = 'mamdani';
    config.defuzzificationMethod = 'centroid';
    processor.setConfiguration(config);
    
    % 测试模糊逻辑推理
    fprintf('\n      - 模糊逻辑推理...');
    testFuzzyInference(processor);
    fprintf(' ✓');
    
    % 测试不确定性处理
    fprintf('\n      - 不确定性处理...');
    testUncertaintyHandling(processor);
    fprintf(' ✓');
    
    % 测试概率推理
    fprintf('\n      - 概率推理...');
    testProbabilisticReasoning(processor);
    fprintf(' ✓');
end

function testFuzzyInference(processor)
% 测试模糊逻辑推理
    % 创建模糊输入数据
    fuzzyInputs = struct();
    fuzzyInputs.sensorReliability = 0.7;
    fuzzyInputs.environmentComplexity = 0.8;
    fuzzyInputs.obstacleDistance = 2.5;
    fuzzyInputs.movementSpeed = 0.5;
    
    % 执行模糊推理
    fuzzyOutput = processor.performFuzzyInference(fuzzyInputs);
    
    % 验证推理结果
    assert(~isempty(fuzzyOutput), '模糊推理输出为空');
    assert(isfield(fuzzyOutput, 'riskLevel'), '模糊输出缺少风险等级');
    assert(isfield(fuzzyOutput, 'recommendedAction'), '模糊输出缺少推荐动作');
    assert(fuzzyOutput.riskLevel >= 0 && fuzzyOutput.riskLevel <= 1, '风险等级超出[0,1]范围');
    
    % 测试不同输入组合
    testCases = {
        struct('sensorReliability', 0.9, 'environmentComplexity', 0.2, 'obstacleDistance', 5.0, 'movementSpeed', 0.3),
        struct('sensorReliability', 0.3, 'environmentComplexity', 0.9, 'obstacleDistance', 1.0, 'movementSpeed', 0.8),
        struct('sensorReliability', 0.6, 'environmentComplexity', 0.5, 'obstacleDistance', 3.0, 'movementSpeed', 0.6)
    };
    
    for i = 1:length(testCases)
        output = processor.performFuzzyInference(testCases{i});
        assert(~isempty(output), sprintf('测试用例%d模糊推理失败', i));
        assert(isfield(output, 'riskLevel'), sprintf('测试用例%d缺少风险等级', i));
    end
end

function testUncertaintyHandling(processor)
% 测试不确定性处理
    % 创建不确定性数据
    uncertainData = struct();
    uncertainData.measurements = [2.1, 2.3, 1.9, 2.4, 2.0]; % 距离测量值
    uncertainData.confidences = [0.8, 0.6, 0.9, 0.5, 0.7]; % 置信度
    uncertainData.sensorTypes = {'lidar', 'camera', 'lidar', 'ultrasonic', 'lidar'};
    
    % 处理不确定性
    processedData = processor.handleUncertainty(uncertainData);
    
    % 验证处理结果
    assert(~isempty(processedData), '不确定性处理结果为空');
    assert(isfield(processedData, 'estimatedValue'), '处理结果缺少估计值');
    assert(isfield(processedData, 'uncertainty'), '处理结果缺少不确定性度量');
    assert(isfield(processedData, 'reliability'), '处理结果缺少可靠性评估');
    
    % 验证估计值合理性
    assert(processedData.estimatedValue > 0, '估计值应为正数');
    assert(processedData.uncertainty >= 0 && processedData.uncertainty <= 1, '不确定性度量超出[0,1]范围');
    assert(processedData.reliability >= 0 && processedData.reliability <= 1, '可靠性评估超出[0,1]范围');
    
    % 测试极端情况
    % 高不确定性情况
    highUncertaintyData = struct();
    highUncertaintyData.measurements = [1.0, 3.0, 0.5, 4.0, 2.0];
    highUncertaintyData.confidences = [0.2, 0.1, 0.3, 0.15, 0.25];
    highUncertaintyData.sensorTypes = {'camera', 'ultrasonic', 'camera', 'ultrasonic', 'camera'};
    
    highUncertaintyResult = processor.handleUncertainty(highUncertaintyData);
    assert(highUncertaintyResult.uncertainty > 0.5, '高不确定性情况未被正确识别');
end

function testProbabilisticReasoning(processor)
% 测试概率推理
    % 创建概率模型输入
    probabilisticInputs = struct();
    probabilisticInputs.priorProbabilities = [0.3, 0.4, 0.3]; % 三种状态的先验概率
    probabilisticInputs.observations = {
        struct('type', 'obstacle_detected', 'probability', 0.8),
        struct('type', 'path_clear', 'probability', 0.6),
        struct('type', 'sensor_noise', 'probability', 0.2)
    };
    probabilisticInputs.stateTransitionMatrix = [
        0.7, 0.2, 0.1;
        0.1, 0.8, 0.1;
        0.2, 0.1, 0.7
    ];
    
    % 执行概率推理
    posteriorProbabilities = processor.performProbabilisticReasoning(probabilisticInputs);
    
    % 验证推理结果
    assert(~isempty(posteriorProbabilities), '概率推理结果为空');
    assert(length(posteriorProbabilities) == 3, '后验概率数量不正确');
    assert(abs(sum(posteriorProbabilities) - 1) < 1e-6, '后验概率和不等于1');
    assert(all(posteriorProbabilities >= 0), '后验概率存在负值');
    
    % 测试贝叶斯更新
    newObservation = struct('type', 'obstacle_confirmed', 'probability', 0.95);
    updatedProbabilities = processor.updateBayesianBelief(posteriorProbabilities, newObservation);
    
    assert(~isempty(updatedProbabilities), '贝叶斯更新结果为空');
    assert(abs(sum(updatedProbabilities) - 1) < 1e-6, '更新后概率和不等于1');
end

function testSensorFusion()
% 测试传感器融合功能
    % 创建传感器融合器
    fusionProcessor = SensorFusionProcessor();
    
    % 设置融合配置
    config = struct();
    config.fusionMethod = 'weighted_average';
    config.sensorWeights = struct('lidar', 0.4, 'camera', 0.3, 'ultrasonic', 0.2, 'imu', 0.1);
    config.temporalWindow = 0.5; % 500ms时间窗口
    fusionProcessor.setConfiguration(config);
    
    % 创建多传感器数据
    sensorDataList = {
        struct('type', 'lidar', 'position', [3.0, 2.0], 'confidence', 0.9, 'timestamp', now),
        struct('type', 'camera', 'position', [3.1, 2.1], 'confidence', 0.7, 'timestamp', now + 0.01),
        struct('type', 'ultrasonic', 'position', [2.9, 1.9], 'confidence', 0.6, 'timestamp', now + 0.02)
    };
    
    % 执行传感器融合
    fusedResult = fusionProcessor.fuseSensorData(sensorDataList);
    
    % 验证融合结果
    assert(~isempty(fusedResult), '传感器融合结果为空');
    assert(isfield(fusedResult, 'position'), '融合结果缺少位置信息');
    assert(isfield(fusedResult, 'confidence'), '融合结果缺少置信度');
    assert(length(fusedResult.position) == 2, '融合位置维度不正确');
    
    % 验证融合位置合理性（应该在输入数据范围内）
    inputPositions = [sensorDataList{1}.position; sensorDataList{2}.position; sensorDataList{3}.position];
    minPos = min(inputPositions);
    maxPos = max(inputPositions);
    assert(all(fusedResult.position >= minPos - 0.5), '融合位置超出合理范围（下界）');
    assert(all(fusedResult.position <= maxPos + 0.5), '融合位置超出合理范围（上界）');
end

function testDynamicEnvironment()
% 测试动态环境处理
    % 创建动态环境处理器
    dynamicProcessor = DynamicEnvironmentProcessor();
    
    % 设置处理器配置
    config = struct();
    config.trackingMethod = 'kalman_filter';
    config.predictionHorizon = 2.0; % 2秒预测
    config.maxTrackingDistance = 10.0;
    config.minTrackingTime = 0.5;
    dynamicProcessor.setConfiguration(config);
    
    % 模拟动态障碍物序列
    timeSteps = 0:0.1:2.0;
    dynamicObstacles = {};
    
    for t = timeSteps
        % 模拟移动障碍物
        obstacle1 = struct();
        obstacle1.id = 'moving_obstacle_1';
        obstacle1.position = [2 + 0.5*t, 3 + 0.2*t]; % 匀速运动
        obstacle1.velocity = [0.5, 0.2];
        obstacle1.timestamp = t;
        
        obstacle2 = struct();
        obstacle2.id = 'moving_obstacle_2';
        obstacle2.position = [8 - 0.3*t, 2 + 0.1*sin(t)]; % 复杂运动
        obstacle2.velocity = [-0.3, 0.1*cos(t)];
        obstacle2.timestamp = t;
        
        dynamicObstacles{end+1} = {obstacle1, obstacle2};
    end
    
    % 处理动态障碍物序列
    for i = 1:length(dynamicObstacles)
        obstacles = dynamicObstacles{i};
        success = dynamicProcessor.updateDynamicObstacles(obstacles);
        assert(success, sprintf('动态障碍物更新失败，时间步%d', i));
    end
    
    % 获取跟踪结果
    trackedObstacles = dynamicProcessor.getTrackedObstacles();
    assert(~isempty(trackedObstacles), '动态障碍物跟踪结果为空');
    assert(length(trackedObstacles) >= 1, '跟踪的障碍物数量不足');
    
    % 验证轨迹预测
    for i = 1:length(trackedObstacles)
        obstacle = trackedObstacles{i};
        assert(isfield(obstacle, 'predictedTrajectory'), '缺少轨迹预测');
        assert(isfield(obstacle, 'velocity'), '缺少速度信息');
        
        trajectory = obstacle.predictedTrajectory;
        assert(size(trajectory, 2) == 2, '轨迹预测维度不正确');
        assert(size(trajectory, 1) > 1, '轨迹预测点数不足');
    end
    
    % 测试碰撞风险评估
    robotPath = Path();
    robotPath.addPoint([1, 1]);
    robotPath.addPoint([5, 4]);
    robotPath.addPoint([9, 7]);
    
    riskAssessment = dynamicProcessor.assessCollisionRisk(robotPath, 2.0);
    assert(~isempty(riskAssessment), '碰撞风险评估结果为空');
    assert(isfield(riskAssessment, 'riskLevel'), '风险评估缺少风险等级');
    assert(isfield(riskAssessment, 'criticalPoints'), '风险评估缺少关键点');
    assert(riskAssessment.riskLevel >= 0 && riskAssessment.riskLevel <= 1, '风险等级超出[0,1]范围');
end