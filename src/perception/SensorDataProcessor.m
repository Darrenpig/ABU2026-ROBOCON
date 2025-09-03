classdef SensorDataProcessor < handle
    % SensorDataProcessor - 传感器数据处理器
    % 负责处理来自激光雷达、摄像头、IMU等传感器的数据
    % 支持ABU2026比赛中的环境感知需求
    
    properties (Access = private)
        % 传感器配置
        sensorConfig = struct(...
            'lidarEnabled', true, ...              % 激光雷达使能
            'cameraEnabled', true, ...             % 摄像头使能
            'imuEnabled', true, ...                % IMU使能
            'ultrasonicEnabled', true, ...         % 超声波传感器使能
            'encoderEnabled', true, ...            % 编码器使能
            'maxSensorRange', 10.0, ...            % 最大传感器范围 (m)
            'minSensorRange', 0.1, ...             % 最小传感器范围 (m)
            'sensorNoiseThreshold', 0.05 ...       % 传感器噪声阈值
        );
        
        % 激光雷达参数
        lidarParams = struct(...
            'maxRange', 10.0, ...                  % 最大测距 (m)
            'minRange', 0.1, ...                   % 最小测距 (m)
            'angleResolution', 0.25, ...           % 角度分辨率 (度)
            'scanFrequency', 10, ...               % 扫描频率 (Hz)
            'noiseStdDev', 0.02, ...               % 噪声标准差 (m)
            'outlierThreshold', 3.0, ...           % 异常值阈值
            'filterWindowSize', 5 ...              % 滤波窗口大小
        );
        
        % 摄像头参数
        cameraParams = struct(...
            'resolution', [640, 480], ...          % 分辨率 [width, height]
            'fov', 60, ...                         % 视场角 (度)
            'frameRate', 30, ...                   % 帧率 (fps)
            'exposureTime', 0.033, ...             % 曝光时间 (s)
            'colorSpace', 'RGB', ...               % 颜色空间
            'compressionQuality', 0.8 ...          % 压缩质量
        );
        
        % IMU参数
        imuParams = struct(...
            'accelerometerRange', 16, ...          % 加速度计量程 (g)
            'gyroscopeRange', 2000, ...            % 陀螺仪量程 (deg/s)
            'magnetometerRange', 4, ...            % 磁力计量程 (gauss)
            'sampleRate', 100, ...                 % 采样率 (Hz)
            'noiseAccel', 0.01, ...                % 加速度计噪声 (g)
            'noiseGyro', 0.1, ...                  % 陀螺仪噪声 (deg/s)
            'noiseMag', 0.1 ...                    % 磁力计噪声 (gauss)
        );
        
        % 数据缓存
        dataBuffer = struct(...
            'lidarData', {{}}, ...                 % 激光雷达数据缓存
            'cameraData', {{}}, ...                % 摄像头数据缓存
            'imuData', {{}}, ...                   % IMU数据缓存
            'ultrasonicData', {{}}, ...            % 超声波数据缓存
            'encoderData', {{}}, ...               % 编码器数据缓存
            'maxBufferSize', 100, ...              % 最大缓存大小
            'bufferOverflowAction', 'overwrite' ... % 缓存溢出处理方式
        );
        
        % 数据融合参数
        fusionParams = struct(...
            'enabled', true, ...                   % 数据融合使能
            'fusionMethod', 'kalman', ...          % 融合方法
            'weightLidar', 0.6, ...                % 激光雷达权重
            'weightCamera', 0.3, ...               % 摄像头权重
            'weightUltrasonic', 0.1, ...           % 超声波权重
            'confidenceThreshold', 0.7, ...        % 置信度阈值
            'temporalWindow', 0.5 ...              % 时间窗口 (s)
        );
        
        % 滤波器
        filters = struct(...
            'lidarFilter', [], ...                 % 激光雷达滤波器
            'imuFilter', [], ...                   % IMU滤波器
            'motionFilter', [], ...                % 运动滤波器
            'noiseFilter', [] ...                  % 噪声滤波器
        );
        
        % 校准参数
        calibrationParams = struct(...
            'lidarOffset', [0, 0, 0], ...          % 激光雷达偏移 [x, y, theta]
            'cameraOffset', [0, 0, 0], ...         % 摄像头偏移
            'imuOffset', [0, 0, 0], ...            % IMU偏移
            'calibrated', false, ...               % 校准状态
            'calibrationTime', 0 ...               % 校准时间
        );
        
        % 性能监控
        performanceMetrics = struct(...
            'dataProcessingRate', 0, ...           % 数据处理速率 (Hz)
            'averageLatency', 0, ...               % 平均延迟 (ms)
            'maxLatency', 0, ...                   % 最大延迟 (ms)
            'dataLossRate', 0, ...                 % 数据丢失率
            'errorCount', 0, ...                   % 错误计数
            'totalProcessedFrames', 0 ...          % 总处理帧数
        );
        
        % 状态管理
        processorState = struct(...
            'isRunning', false, ...                % 运行状态
            'lastUpdateTime', 0, ...               % 最后更新时间
            'currentMode', 'normal', ...           % 当前模式
            'errorState', false ...                % 错误状态
        );
        
        % 日志记录
        logger = [];
        logLevel = 'INFO';
    end
    
    methods (Access = public)
        function obj = SensorDataProcessor(config)
            % 构造函数
            if nargin > 0 && isstruct(config)
                obj.updateConfiguration(config);
            end
            
            obj.initializeFilters();
            obj.initializeBuffers();
            
            obj.logMessage('INFO', 'SensorDataProcessor initialized successfully');
        end
        
        function success = startProcessing(obj)
            % 启动数据处理
            try
                obj.processorState.isRunning = true;
                obj.processorState.lastUpdateTime = datetime('now');
                obj.processorState.errorState = false;
                
                obj.logMessage('INFO', 'Sensor data processing started');
                success = true;
            catch ME
                obj.logMessage('ERROR', ['Failed to start processing: ' ME.message]);
                success = false;
            end
        end
        
        function success = stopProcessing(obj)
            % 停止数据处理
            try
                obj.processorState.isRunning = false;
                obj.clearBuffers();
                
                obj.logMessage('INFO', 'Sensor data processing stopped');
                success = true;
            catch ME
                obj.logMessage('ERROR', ['Failed to stop processing: ' ME.message]);
                success = false;
            end
        end
        
        function processedData = processLidarData(obj, rawLidarData)
            % 处理激光雷达数据
            startTime = tic;
            
            try
                % 数据预处理
                filteredData = obj.filterLidarData(rawLidarData);
                
                % 异常值检测和移除
                cleanedData = obj.removeOutliers(filteredData, obj.lidarParams.outlierThreshold);
                
                % 噪声滤波
                smoothedData = obj.applyNoiseFilter(cleanedData, 'lidar');
                
                % 校准补偿
                calibratedData = obj.applyCalibration(smoothedData, 'lidar');
                
                % 数据格式化
                processedData = obj.formatLidarData(calibratedData);
                
                % 添加到缓存
                obj.addToBuffer('lidarData', processedData);
                
                % 更新性能指标
                processingTime = toc(startTime) * 1000; % ms
                obj.updatePerformanceMetrics('lidar', processingTime);
                
                obj.logMessage('DEBUG', ['Lidar data processed in ' num2str(processingTime) 'ms']);
                
            catch ME
                obj.logMessage('ERROR', ['Lidar data processing failed: ' ME.message]);
                processedData = [];
                obj.performanceMetrics.errorCount = obj.performanceMetrics.errorCount + 1;
            end
        end
        
        function processedData = processCameraData(obj, rawCameraData)
            % 处理摄像头数据
            startTime = tic;
            
            try
                % 图像预处理
                preprocessedImage = obj.preprocessImage(rawCameraData);
                
                % 特征提取
                features = obj.extractImageFeatures(preprocessedImage);
                
                % 目标检测
                detectedObjects = obj.detectObjects(preprocessedImage);
                
                % 深度估计（如果是双目摄像头）
                depthMap = obj.estimateDepth(preprocessedImage);
                
                % 数据格式化
                processedData = struct(...
                    'image', preprocessedImage, ...
                    'features', features, ...
                    'objects', detectedObjects, ...
                    'depthMap', depthMap, ...
                    'timestamp', datetime('now'), ...
                    'quality', obj.assessImageQuality(preprocessedImage)...
                );
                
                % 添加到缓存
                obj.addToBuffer('cameraData', processedData);
                
                % 更新性能指标
                processingTime = toc(startTime) * 1000; % ms
                obj.updatePerformanceMetrics('camera', processingTime);
                
                obj.logMessage('DEBUG', ['Camera data processed in ' num2str(processingTime) 'ms']);
                
            catch ME
                obj.logMessage('ERROR', ['Camera data processing failed: ' ME.message]);
                processedData = [];
                obj.performanceMetrics.errorCount = obj.performanceMetrics.errorCount + 1;
            end
        end
        
        function processedData = processIMUData(obj, rawIMUData)
            % 处理IMU数据
            startTime = tic;
            
            try
                % 数据预处理
                filteredData = obj.filterIMUData(rawIMUData);
                
                % 校准补偿
                calibratedData = obj.applyCalibration(filteredData, 'imu');
                
                % 姿态解算
                orientation = obj.calculateOrientation(calibratedData);
                
                % 运动状态估计
                motionState = obj.estimateMotionState(calibratedData);
                
                % 数据格式化
                processedData = struct(...
                    'acceleration', calibratedData.accel, ...
                    'angularVelocity', calibratedData.gyro, ...
                    'magneticField', calibratedData.mag, ...
                    'orientation', orientation, ...
                    'motionState', motionState, ...
                    'timestamp', datetime('now'), ...
                    'quality', obj.assessIMUQuality(calibratedData)...
                );
                
                % 添加到缓存
                obj.addToBuffer('imuData', processedData);
                
                % 更新性能指标
                processingTime = toc(startTime) * 1000; % ms
                obj.updatePerformanceMetrics('imu', processingTime);
                
                obj.logMessage('DEBUG', ['IMU data processed in ' num2str(processingTime) 'ms']);
                
            catch ME
                obj.logMessage('ERROR', ['IMU data processing failed: ' ME.message]);
                processedData = [];
                obj.performanceMetrics.errorCount = obj.performanceMetrics.errorCount + 1;
            end
        end
        
        function fusedData = fuseSensorData(obj, sensorDataMap)
            % 融合多传感器数据
            startTime = tic;
            
            try
                if ~obj.fusionParams.enabled
                    fusedData = [];
                    return;
                end
                
                % 获取各传感器数据
                lidarData = [];
                cameraData = [];
                imuData = [];
                ultrasonicData = [];
                
                if sensorDataMap.isKey('lidar')
                    lidarData = sensorDataMap('lidar');
                end
                if sensorDataMap.isKey('camera')
                    cameraData = sensorDataMap('camera');
                end
                if sensorDataMap.isKey('imu')
                    imuData = sensorDataMap('imu');
                end
                if sensorDataMap.isKey('ultrasonic')
                    ultrasonicData = sensorDataMap('ultrasonic');
                end
                
                % 时间同步
                synchronizedData = obj.synchronizeSensorData(lidarData, cameraData, imuData, ultrasonicData);
                
                % 数据融合
                switch obj.fusionParams.fusionMethod
                    case 'kalman'
                        fusedData = obj.kalmanFusion(synchronizedData);
                    case 'weighted'
                        fusedData = obj.weightedFusion(synchronizedData);
                    case 'bayesian'
                        fusedData = obj.bayesianFusion(synchronizedData);
                    otherwise
                        fusedData = obj.simpleFusion(synchronizedData);
                end
                
                % 置信度评估
                fusedData.confidence = obj.assessFusionConfidence(fusedData, synchronizedData);
                
                % 更新性能指标
                processingTime = toc(startTime) * 1000; % ms
                obj.updatePerformanceMetrics('fusion', processingTime);
                
                obj.logMessage('DEBUG', ['Sensor fusion completed in ' num2str(processingTime) 'ms']);
                
            catch ME
                obj.logMessage('ERROR', ['Sensor fusion failed: ' ME.message]);
                fusedData = [];
                obj.performanceMetrics.errorCount = obj.performanceMetrics.errorCount + 1;
            end
        end
        
        function success = calibrateSensors(obj, calibrationData)
            % 校准传感器
            try
                % 激光雷达校准
                if isfield(calibrationData, 'lidar')
                    obj.calibrationParams.lidarOffset = obj.calculateLidarOffset(calibrationData.lidar);
                end
                
                % 摄像头校准
                if isfield(calibrationData, 'camera')
                    obj.calibrationParams.cameraOffset = obj.calculateCameraOffset(calibrationData.camera);
                end
                
                % IMU校准
                if isfield(calibrationData, 'imu')
                    obj.calibrationParams.imuOffset = obj.calculateIMUOffset(calibrationData.imu);
                end
                
                obj.calibrationParams.calibrated = true;
                obj.calibrationParams.calibrationTime = datetime('now');
                
                obj.logMessage('INFO', 'Sensor calibration completed successfully');
                success = true;
            catch ME
                obj.logMessage('ERROR', ['Sensor calibration failed: ' ME.message]);
                success = false;
            end
        end
        
        function data = getBufferedData(obj, sensorType, count)
            % 获取缓存数据
            if nargin < 3
                count = 1;
            end
            
            fieldName = [sensorType 'Data'];
            if isfield(obj.dataBuffer, fieldName)
                buffer = obj.dataBuffer.(fieldName);
                if length(buffer) >= count
                    data = buffer(end-count+1:end);
                else
                    data = buffer;
                end
            else
                data = {};
            end
        end
        
        function metrics = getPerformanceMetrics(obj)
            % 获取性能指标
            metrics = obj.performanceMetrics;
        end
        
        function status = getProcessorStatus(obj)
            % 获取处理器状态
            status = obj.processorState;
            status.bufferStatus = obj.getBufferStatus();
            status.calibrationStatus = obj.calibrationParams.calibrated;
        end
        
        function updateConfiguration(obj, newConfig)
            % 更新配置参数
            if isstruct(newConfig)
                % 更新传感器配置
                if isfield(newConfig, 'sensorConfig')
                    obj.updateStructFields(obj.sensorConfig, newConfig.sensorConfig);
                end
                
                % 更新激光雷达参数
                if isfield(newConfig, 'lidarParams')
                    obj.updateStructFields(obj.lidarParams, newConfig.lidarParams);
                end
                
                % 更新摄像头参数
                if isfield(newConfig, 'cameraParams')
                    obj.updateStructFields(obj.cameraParams, newConfig.cameraParams);
                end
                
                % 更新IMU参数
                if isfield(newConfig, 'imuParams')
                    obj.updateStructFields(obj.imuParams, newConfig.imuParams);
                end
                
                % 更新融合参数
                if isfield(newConfig, 'fusionParams')
                    obj.updateStructFields(obj.fusionParams, newConfig.fusionParams);
                end
                
                obj.logMessage('INFO', 'Configuration updated successfully');
            end
        end
        
        function processedData = processLaserData(obj, laserData)
        % 处理激光雷达数据
        % 输入：laserData - 激光雷达数据结构体
        %       包含字段：ranges, angles, timestamp
        % 输出：processedData - 处理后的数据结构
            
            startTime = tic;
            
            try
                % 验证输入数据
                if ~isstruct(laserData) || ~isfield(laserData, 'ranges') || ~isfield(laserData, 'angles')
                    error('Invalid laser data format');
                end
                
                % 数据预处理
                ranges = laserData.ranges;
                angles = laserData.angles;
                
                % 移除无效数据点
                validIndices = ~isnan(ranges) & ~isinf(ranges) & ranges > 0;
                ranges = ranges(validIndices);
                angles = angles(validIndices);
                
                % 应用噪声滤波
                if obj.sensorConfig.lidarEnabled
                    filteredData = struct('ranges', ranges, 'angles', angles);
                    filteredData = obj.applyNoiseFilter(filteredData, 'lidar');
                    ranges = filteredData.ranges;
                    angles = filteredData.angles;
                end
                
                % 移除离群点
                outlierData = struct('ranges', ranges, 'angles', angles);
                cleanedData = obj.removeOutliers(outlierData, obj.lidarParams.outlierThreshold);
                ranges = cleanedData.ranges;
                angles = cleanedData.angles;
                
                % 应用校准参数
                if obj.calibrationParams.calibrated
                    calibrationData = struct('ranges', ranges, 'angles', angles);
                    calibratedData = obj.applyCalibration(calibrationData, 'lidar');
                    ranges = calibratedData.ranges;
                    angles = calibratedData.angles;
                end
                
                % 格式化处理后的数据
                processedData = obj.formatLaserData(ranges, angles, laserData.timestamp);
                
                % 存储到缓冲区
                obj.storeLaserData(processedData);
                
                % 更新性能指标
                processingTime = toc(startTime) * 1000; % ms
                obj.updatePerformanceMetrics('laser', processingTime);
                
                obj.logMessage('DEBUG', ['Laser data processed in ' num2str(processingTime) 'ms']);
                
            catch ME
                obj.logMessage('ERROR', ['Laser data processing failed: ' ME.message]);
                processedData = [];
                obj.performanceMetrics.errorCount = obj.performanceMetrics.errorCount + 1;
            end
        end
        
        function reset(obj)
        % 重置处理器状态 重置处理器
            obj.clearBuffers();
            obj.resetPerformanceMetrics();
            obj.processorState.errorState = false;
            obj.processorState.lastUpdateTime = datetime('now');
            
            obj.logMessage('INFO', 'SensorDataProcessor reset completed');
        end
        
        function formattedData = formatLaserData(obj, ranges, angles, timestamp)
        % 格式化激光雷达数据
        % 输入：ranges - 距离数据数组
        %       angles - 角度数据数组
        %       timestamp - 时间戳
        % 输出：formattedData - 格式化后的数据结构
            
            formattedData = struct();
            formattedData.ranges = ranges(:);  % 确保为列向量
            formattedData.angles = angles(:);  % 确保为列向量
            formattedData.timestamp = timestamp;
            formattedData.frame_id = 'laser_frame';
            formattedData.range_min = min(ranges);
            formattedData.range_max = max(ranges);
            formattedData.angle_min = min(angles);
            formattedData.angle_max = max(angles);
            formattedData.data_points = length(ranges);
            
            % 转换为笛卡尔坐标
            [x, y] = pol2cart(angles, ranges);
            formattedData.cartesian_x = x;
            formattedData.cartesian_y = y;
        end
        
        function storeLaserData(obj, processedData)
        % 存储激光雷达数据到缓冲区
        % 输入：processedData - 处理后的激光雷达数据
            
            % 检查缓冲区是否已初始化
            if ~isfield(obj.dataBuffer, 'laserData')
                obj.dataBuffer.laserData = {};
            end
            
            % 添加数据到缓冲区
            obj.dataBuffer.laserData{end+1} = processedData;
            
            % 维护缓冲区大小
            if length(obj.dataBuffer.laserData) > obj.dataBuffer.maxBufferSize
                obj.dataBuffer.laserData(1) = [];  % 移除最旧的数据
            end
            
            % 更新最后处理时间
            obj.processorState.lastUpdateTime = datetime('now');
        end
    end
    
    methods (Access = private)
        function initializeFilters(obj)
            % 初始化滤波器
            % 这里可以初始化各种滤波器，如卡尔曼滤波器、粒子滤波器等
            obj.filters.lidarFilter = obj.createLidarFilter();
            obj.filters.imuFilter = obj.createIMUFilter();
            obj.filters.motionFilter = obj.createMotionFilter();
            obj.filters.noiseFilter = obj.createNoiseFilter();
        end
        
        function initializeBuffers(obj)
            % 初始化数据缓存
            obj.dataBuffer.lidarData = {};
            obj.dataBuffer.cameraData = {};
            obj.dataBuffer.imuData = {};
            obj.dataBuffer.ultrasonicData = {};
            obj.dataBuffer.encoderData = {};
        end
        
        function filteredData = filterLidarData(obj, rawData)
            % 激光雷达数据滤波
            % 距离滤波
            validIndices = rawData.ranges >= obj.lidarParams.minRange & ...
                          rawData.ranges <= obj.lidarParams.maxRange;
            
            filteredData = rawData;
            filteredData.ranges = rawData.ranges(validIndices);
            filteredData.angles = rawData.angles(validIndices);
            
            % 中值滤波去除噪声
            if length(filteredData.ranges) > obj.lidarParams.filterWindowSize
                filteredData.ranges = medfilt1(filteredData.ranges, obj.lidarParams.filterWindowSize);
            end
        end
        
        function cleanedData = removeOutliers(obj, data, threshold)
            % 移除异常值
            if isempty(data.ranges)
                cleanedData = data;
                return;
            end
            
            % 使用Z-score方法检测异常值
            meanVal = mean(data.ranges);
            stdVal = std(data.ranges);
            zScores = abs(data.ranges - meanVal) / stdVal;
            
            validIndices = zScores < threshold;
            
            cleanedData = data;
            cleanedData.ranges = data.ranges(validIndices);
            cleanedData.angles = data.angles(validIndices);
        end
        
        function smoothedData = applyNoiseFilter(obj, data, sensorType)
            % 应用噪声滤波
            smoothedData = data;
            
            switch sensorType
                case 'lidar'
                    if ~isempty(obj.filters.lidarFilter) && ~isempty(data.ranges)
                        smoothedData.ranges = obj.filters.lidarFilter.filter(data.ranges);
                    end
                case 'imu'
                    if ~isempty(obj.filters.imuFilter)
                        smoothedData.accel = obj.filters.imuFilter.filterAccel(data.accel);
                        smoothedData.gyro = obj.filters.imuFilter.filterGyro(data.gyro);
                        smoothedData.mag = obj.filters.imuFilter.filterMag(data.mag);
                    end
            end
        end
        
        function calibratedData = applyCalibration(obj, data, sensorType)
            % 应用校准补偿
            calibratedData = data;
            
            if ~obj.calibrationParams.calibrated
                return;
            end
            
            switch sensorType
                case 'lidar'
                    offset = obj.calibrationParams.lidarOffset;
                    % 应用位置和角度偏移
                    calibratedData.offset = offset;
                case 'imu'
                    offset = obj.calibrationParams.imuOffset;
                    % 应用IMU偏移补偿
                    calibratedData.accel = data.accel - offset(1:3);
                    calibratedData.gyro = data.gyro - offset(4:6);
                    calibratedData.mag = data.mag - offset(7:9);
            end
        end
        
        function formattedData = formatLidarData(obj, data)
            % 格式化激光雷达数据
            formattedData = struct(...
                'ranges', data.ranges, ...
                'angles', data.angles, ...
                'intensities', [], ...
                'timestamp', datetime('now'), ...
                'frameId', 'lidar_frame', ...
                'quality', obj.assessLidarQuality(data)...
            );
            
            % 转换为笛卡尔坐标
            if ~isempty(data.ranges) && ~isempty(data.angles)
                [x, y] = pol2cart(data.angles, data.ranges);
                formattedData.cartesian = [x(:), y(:)];
            end
        end
        
        function preprocessedImage = preprocessImage(obj, rawImage)
            % 图像预处理
            preprocessedImage = rawImage;
            
            % 图像增强
            if size(rawImage, 3) == 3
                % 彩色图像处理
                preprocessedImage = imadjust(rawImage);
            else
                % 灰度图像处理
                preprocessedImage = histeq(rawImage);
            end
            
            % 噪声去除
            preprocessedImage = imgaussfilt(preprocessedImage, 0.5);
        end
        
        function features = extractImageFeatures(obj, image)
            % 提取图像特征
            features = struct();
            
            % 边缘检测
            if size(image, 3) == 3
                grayImage = rgb2gray(image);
            else
                grayImage = image;
            end
            
            features.edges = edge(grayImage, 'canny');
            
            % 角点检测
            corners = detectHarrisFeatures(grayImage);
            features.corners = corners.Location;
            
            % 直线检测
            [H, T, R] = hough(features.edges);
            peaks = houghpeaks(H, 10);
            lines = houghlines(features.edges, T, R, peaks);
            features.lines = lines;
        end
        
        function objects = detectObjects(obj, image)
            % 目标检测
            objects = [];
            
            % 这里可以实现具体的目标检测算法
            % 例如：颜色检测、形状检测、模板匹配等
            
            % 简单的颜色检测示例
            if size(image, 3) == 3
                % 检测红色目标
                redMask = (image(:,:,1) > 200) & (image(:,:,2) < 100) & (image(:,:,3) < 100);
                redObjects = regionprops(redMask, 'BoundingBox', 'Centroid', 'Area');
                
                for i = 1:length(redObjects)
                    if redObjects(i).Area > 100  % 最小面积阈值
                        objects(end+1) = struct(...
                            'type', 'red_object', ...
                            'boundingBox', redObjects(i).BoundingBox, ...
                            'centroid', redObjects(i).Centroid, ...
                            'area', redObjects(i).Area, ...
                            'confidence', 0.8...
                        );
                    end
                end
            end
        end
        
        function depthMap = estimateDepth(obj, image)
            % 深度估计
            depthMap = [];
            
            % 这里可以实现深度估计算法
            % 例如：双目视觉、单目深度估计等
        end
        
        function quality = assessImageQuality(obj, image)
            % 评估图像质量
            if isempty(image)
                quality = 0;
                return;
            end
            
            % 计算图像清晰度（基于梯度）
            if size(image, 3) == 3
                grayImage = rgb2gray(image);
            else
                grayImage = image;
            end
            
            [Gx, Gy] = gradient(double(grayImage));
            sharpness = mean(sqrt(Gx(:).^2 + Gy(:).^2));
            
            % 归一化到0-1范围
            quality = min(sharpness / 50, 1.0);
        end
        
        function filteredData = filterIMUData(obj, rawData)
            % IMU数据滤波
            filteredData = rawData;
            
            % 低通滤波去除高频噪声
            if ~isempty(obj.filters.imuFilter)
                filteredData.accel = obj.filters.imuFilter.lowPassFilter(rawData.accel);
                filteredData.gyro = obj.filters.imuFilter.lowPassFilter(rawData.gyro);
                filteredData.mag = obj.filters.imuFilter.lowPassFilter(rawData.mag);
            end
        end
        
        function orientation = calculateOrientation(obj, imuData)
            % 姿态解算
            % 使用互补滤波器或卡尔曼滤波器进行姿态解算
            
            % 简化的姿态计算
            accel = imuData.accel;
            gyro = imuData.gyro;
            
            % 从加速度计计算倾斜角
            roll = atan2(accel(2), accel(3));
            pitch = atan2(-accel(1), sqrt(accel(2)^2 + accel(3)^2));
            
            % 从陀螺仪积分得到角度变化
            dt = 0.01; % 假设采样间隔为10ms
            gyroRoll = gyro(1) * dt;
            gyroPitch = gyro(2) * dt;
            gyroYaw = gyro(3) * dt;
            
            % 互补滤波
            alpha = 0.98;
            orientation = struct(...
                'roll', alpha * gyroRoll + (1 - alpha) * roll, ...
                'pitch', alpha * gyroPitch + (1 - alpha) * pitch, ...
                'yaw', gyroYaw, ...
                'quaternion', [1, 0, 0, 0] ... % 简化的四元数
            );
        end
        
        function motionState = estimateMotionState(obj, imuData)
            % 运动状态估计
            accel = imuData.accel;
            gyro = imuData.gyro;
            
            % 计算运动强度
            accelMagnitude = norm(accel);
            gyroMagnitude = norm(gyro);
            
            % 判断运动状态
            if accelMagnitude < 0.5 && gyroMagnitude < 0.1
                state = 'stationary';
            elseif accelMagnitude < 2.0 && gyroMagnitude < 1.0
                state = 'slow_motion';
            elseif accelMagnitude < 5.0 && gyroMagnitude < 3.0
                state = 'normal_motion';
            else
                state = 'fast_motion';
            end
            
            motionState = struct(...
                'state', state, ...
                'accelMagnitude', accelMagnitude, ...
                'gyroMagnitude', gyroMagnitude, ...
                'confidence', 0.8...
            );
        end
        
        function quality = assessIMUQuality(obj, imuData)
            % 评估IMU数据质量
            accel = imuData.accel;
            gyro = imuData.gyro;
            mag = imuData.mag;
            
            % 检查数据范围
            accelInRange = all(abs(accel) <= obj.imuParams.accelerometerRange);
            gyroInRange = all(abs(gyro) <= obj.imuParams.gyroscopeRange);
            magInRange = all(abs(mag) <= obj.imuParams.magnetometerRange);
            
            % 检查数据变化率
            accelVariation = std(accel);
            gyroVariation = std(gyro);
            
            % 综合质量评估
            if accelInRange && gyroInRange && magInRange
                if accelVariation < 0.1 && gyroVariation < 0.1
                    quality = 0.9; % 高质量
                else
                    quality = 0.7; % 中等质量
                end
            else
                quality = 0.3; % 低质量
            end
        end
        
        function quality = assessLidarQuality(obj, lidarData)
            % 评估激光雷达数据质量
            if isempty(lidarData.ranges)
                quality = 0;
                return;
            end
            
            % 检查有效数据点比例
            validRatio = sum(~isnan(lidarData.ranges) & ~isinf(lidarData.ranges)) / length(lidarData.ranges);
            
            % 检查数据连续性
            continuity = 1 - sum(abs(diff(lidarData.ranges)) > 1.0) / (length(lidarData.ranges) - 1);
            
            % 综合质量评估
            quality = 0.6 * validRatio + 0.4 * continuity;
        end
        
        function synchronizedData = synchronizeSensorData(obj, lidarData, cameraData, imuData, ultrasonicData)
            % 传感器数据时间同步
            synchronizedData = struct();
            
            % 获取最新的时间戳作为参考
            referenceTime = datetime('now');
            timeWindow = obj.fusionParams.temporalWindow;
            
            % 同步激光雷达数据
            if ~isempty(lidarData) && abs(lidarData.timestamp - referenceTime) * 24 * 3600 < timeWindow
                synchronizedData.lidar = lidarData;
            end
            
            % 同步摄像头数据
            if ~isempty(cameraData) && abs(cameraData.timestamp - referenceTime) * 24 * 3600 < timeWindow
                synchronizedData.camera = cameraData;
            end
            
            % 同步IMU数据
            if ~isempty(imuData) && abs(imuData.timestamp - referenceTime) * 24 * 3600 < timeWindow
                synchronizedData.imu = imuData;
            end
            
            % 同步超声波数据
            if ~isempty(ultrasonicData) && abs(ultrasonicData.timestamp - referenceTime) * 24 * 3600 < timeWindow
                synchronizedData.ultrasonic = ultrasonicData;
            end
        end
        
        function fusedData = kalmanFusion(obj, synchronizedData)
            % 卡尔曼滤波融合
            fusedData = struct();
            
            % 这里实现卡尔曼滤波融合算法
            % 简化实现
            fusedData.position = [0, 0];
            fusedData.velocity = [0, 0];
            fusedData.orientation = 0;
            fusedData.timestamp = datetime('now');
        end
        
        function fusedData = weightedFusion(obj, synchronizedData)
            % 加权融合
            fusedData = struct();
            
            totalWeight = 0;
            fusedPosition = [0, 0];
            
            % 激光雷达数据融合
            if isfield(synchronizedData, 'lidar')
                weight = obj.fusionParams.weightLidar;
                % 从激光雷达数据提取位置信息
                lidarPosition = obj.extractPositionFromLidar(synchronizedData.lidar);
                fusedPosition = fusedPosition + weight * lidarPosition;
                totalWeight = totalWeight + weight;
            end
            
            % 摄像头数据融合
            if isfield(synchronizedData, 'camera')
                weight = obj.fusionParams.weightCamera;
                % 从摄像头数据提取位置信息
                cameraPosition = obj.extractPositionFromCamera(synchronizedData.camera);
                fusedPosition = fusedPosition + weight * cameraPosition;
                totalWeight = totalWeight + weight;
            end
            
            % 超声波数据融合
            if isfield(synchronizedData, 'ultrasonic')
                weight = obj.fusionParams.weightUltrasonic;
                % 从超声波数据提取位置信息
                ultrasonicPosition = obj.extractPositionFromUltrasonic(synchronizedData.ultrasonic);
                fusedPosition = fusedPosition + weight * ultrasonicPosition;
                totalWeight = totalWeight + weight;
            end
            
            % 归一化
            if totalWeight > 0
                fusedPosition = fusedPosition / totalWeight;
            end
            
            fusedData.position = fusedPosition;
            fusedData.timestamp = datetime('now');
        end
        
        function fusedData = bayesianFusion(obj, synchronizedData)
            % 贝叶斯融合
            fusedData = struct();
            
            % 这里实现贝叶斯融合算法
            % 简化实现
            fusedData.position = [0, 0];
            fusedData.uncertainty = eye(2);
            fusedData.timestamp = datetime('now');
        end
        
        function fusedData = simpleFusion(obj, synchronizedData)
            % 简单融合
            fusedData = struct();
            
            % 简单平均融合
            positions = [];
            
            if isfield(synchronizedData, 'lidar')
                positions(end+1, :) = obj.extractPositionFromLidar(synchronizedData.lidar);
            end
            
            if isfield(synchronizedData, 'camera')
                positions(end+1, :) = obj.extractPositionFromCamera(synchronizedData.camera);
            end
            
            if ~isempty(positions)
                fusedData.position = mean(positions, 1);
            else
                fusedData.position = [0, 0];
            end
            
            fusedData.timestamp = datetime('now');
        end
        
        function confidence = assessFusionConfidence(obj, fusedData, synchronizedData)
            % 评估融合置信度
            confidence = 0.5; % 默认置信度
            
            % 根据可用传感器数量调整置信度
            sensorCount = 0;
            if isfield(synchronizedData, 'lidar')
                sensorCount = sensorCount + 1;
            end
            if isfield(synchronizedData, 'camera')
                sensorCount = sensorCount + 1;
            end
            if isfield(synchronizedData, 'imu')
                sensorCount = sensorCount + 1;
            end
            if isfield(synchronizedData, 'ultrasonic')
                sensorCount = sensorCount + 1;
            end
            
            % 传感器越多，置信度越高
            confidence = min(0.3 + 0.2 * sensorCount, 1.0);
        end
        
        function position = extractPositionFromLidar(obj, lidarData)
            % 从激光雷达数据提取位置信息
            % 简化实现：使用最近障碍物的位置
            if ~isempty(lidarData.ranges)
                [minRange, minIdx] = min(lidarData.ranges);
                angle = lidarData.angles(minIdx);
                [x, y] = pol2cart(angle, minRange);
                position = [x, y];
            else
                position = [0, 0];
            end
        end
        
        function position = extractPositionFromCamera(obj, cameraData)
            % 从摄像头数据提取位置信息
            % 简化实现：使用检测到的目标位置
            if ~isempty(cameraData.objects)
                % 使用第一个检测到的目标
                centroid = cameraData.objects(1).centroid;
                % 将像素坐标转换为世界坐标（需要相机标定参数）
                position = [centroid(1) / 100, centroid(2) / 100]; % 简化转换
            else
                position = [0, 0];
            end
        end
        
        function position = extractPositionFromUltrasonic(obj, ultrasonicData)
            % 从超声波数据提取位置信息
            % 简化实现
            if ~isempty(ultrasonicData) && isfield(ultrasonicData, 'distance')
                % 假设超声波传感器朝前
                position = [ultrasonicData.distance, 0];
            else
                position = [0, 0];
            end
        end
        
        function addToBuffer(obj, bufferName, data)
            % 添加数据到缓存
            if isfield(obj.dataBuffer, bufferName)
                buffer = obj.dataBuffer.(bufferName);
                buffer{end+1} = data;
                
                % 检查缓存大小限制
                if length(buffer) > obj.dataBuffer.maxBufferSize
                    switch obj.dataBuffer.bufferOverflowAction
                        case 'overwrite'
                            buffer(1) = [];
                        case 'drop'
                            % 丢弃新数据
                            buffer(end) = [];
                    end
                end
                
                obj.dataBuffer.(bufferName) = buffer;
            end
        end
        
        function clearBuffers(obj)
            % 清空所有缓存
            obj.dataBuffer.lidarData = {};
            obj.dataBuffer.cameraData = {};
            obj.dataBuffer.imuData = {};
            obj.dataBuffer.ultrasonicData = {};
            obj.dataBuffer.encoderData = {};
        end
        
        function status = getBufferStatus(obj)
            % 获取缓存状态
            status = struct(...
                'lidarBufferSize', length(obj.dataBuffer.lidarData), ...
                'cameraBufferSize', length(obj.dataBuffer.cameraData), ...
                'imuBufferSize', length(obj.dataBuffer.imuData), ...
                'ultrasonicBufferSize', length(obj.dataBuffer.ultrasonicData), ...
                'encoderBufferSize', length(obj.dataBuffer.encoderData), ...
                'maxBufferSize', obj.dataBuffer.maxBufferSize...
            );
        end
        
        function updatePerformanceMetrics(obj, sensorType, processingTime)
            % 更新性能指标
            obj.performanceMetrics.totalProcessedFrames = obj.performanceMetrics.totalProcessedFrames + 1;
            
            % 更新延迟统计
            if processingTime > obj.performanceMetrics.maxLatency
                obj.performanceMetrics.maxLatency = processingTime;
            end
            
            % 计算平均延迟
            alpha = 0.1; % 平滑因子
            obj.performanceMetrics.averageLatency = ...
                alpha * processingTime + (1 - alpha) * obj.performanceMetrics.averageLatency;
            
            % 计算处理速率
            currentTime = datetime('now');
            if obj.processorState.lastUpdateTime > 0
                deltaTime = (currentTime - obj.processorState.lastUpdateTime) * 24 * 3600; % 秒
                if deltaTime > 0
                    obj.performanceMetrics.dataProcessingRate = 1 / deltaTime;
                end
            end
            
            obj.processorState.lastUpdateTime = currentTime;
        end
        
        function resetPerformanceMetrics(obj)
            % 重置性能指标
            obj.performanceMetrics.dataProcessingRate = 0;
            obj.performanceMetrics.averageLatency = 0;
            obj.performanceMetrics.maxLatency = 0;
            obj.performanceMetrics.dataLossRate = 0;
            obj.performanceMetrics.errorCount = 0;
            obj.performanceMetrics.totalProcessedFrames = 0;
        end
        
        function updateStructFields(obj, targetStruct, sourceStruct)
            % 更新结构体字段
            fields = fieldnames(sourceStruct);
            for i = 1:length(fields)
                if isfield(targetStruct, fields{i})
                    targetStruct.(fields{i}) = sourceStruct.(fields{i});
                end
            end
        end
        
        function offset = calculateLidarOffset(obj, calibrationData)
            % 计算激光雷达偏移
            % 这里实现具体的校准算法
            offset = [0, 0, 0]; % [x, y, theta]
        end
        
        function offset = calculateCameraOffset(obj, calibrationData)
            % 计算摄像头偏移
            % 这里实现具体的校准算法
            offset = [0, 0, 0]; % [x, y, z]
        end
        
        function offset = calculateIMUOffset(obj, calibrationData)
            % 计算IMU偏移
            % 这里实现具体的校准算法
            offset = zeros(1, 9); % [accel_x, accel_y, accel_z, gyro_x, gyro_y, gyro_z, mag_x, mag_y, mag_z]
        end
        
        function filter = createLidarFilter(obj)
            % 创建激光雷达滤波器
            filter = struct();
            filter.filter = @(data) medfilt1(data, 3); % 简单中值滤波
        end
        
        function filter = createIMUFilter(obj)
            % 创建IMU滤波器
            filter = struct();
            filter.lowPassFilter = @(data) data; % 简化实现
            filter.filterAccel = @(data) data;
            filter.filterGyro = @(data) data;
            filter.filterMag = @(data) data;
        end
        
        function filter = createMotionFilter(obj)
            % 创建运动滤波器
            filter = struct();
        end
        
        function filter = createNoiseFilter(obj)
            % 创建噪声滤波器
            filter = struct();
        end
        
        function logMessage(obj, level, message)
            % 记录日志消息
            timestamp = char(datetime('now'), 'yyyy-MM-dd HH:mm:ss.SSS');
            logEntry = ['[' timestamp '] [' level '] SensorDataProcessor: ' message];
            
            % 输出到命令窗口
            if strcmp(level, 'ERROR') || strcmp(level, 'CRITICAL')
                fprintf(2, '%s\n', logEntry);
            else
                fprintf('%s\n', logEntry);
            end
        end
    end
end