classdef EnvironmentMapProcessor < handle
    % EnvironmentMapProcessor - 环境地图处理器
    % 负责地图构建、更新、模糊环境处理和地图管理
    % 支持ABU2026比赛中的环境感知和导航需求
    
    properties (Access = private)
        % 地图配置
        mapConfig = struct(...
            'mapType', 'occupancy', ...            % 地图类型：occupancy, cost, semantic
            'resolution', 0.05, ...               % 地图分辨率 (m/pixel)
            'mapSize', [1000, 1000], ...           % 地图大小 [width, height] (pixels)
            'origin', [0, 0], ...                  % 地图原点 [x, y] (m)
            'maxRange', 10.0, ...                  % 最大建图范围 (m)
            'minRange', 0.1, ...                   % 最小建图范围 (m)
            'updateRate', 10 ...                   % 地图更新频率 (Hz)
        );
        
        % 占用栅格地图
        occupancyGrid = [];
        
        % 代价地图
        costMap = [];
        
        % 语义地图
        semanticMap = [];
        
        % 模糊环境处理参数
        fuzzyParams = struct(...
            'enabled', true, ...                   % 模糊处理使能
            'uncertaintyThreshold', 0.3, ...       % 不确定性阈值
            'fuzzyRadius', 0.5, ...                % 模糊半径 (m)
            'confidenceDecay', 0.95, ...           % 置信度衰减因子
            'temporalWindow', 5.0, ...             % 时间窗口 (s)
            'spatialSmoothing', true, ...          % 空间平滑使能
            'temporalSmoothing', true ...          % 时间平滑使能
        );
        
        % SLAM参数
        slamParams = struct(...
            'method', 'gmapping', ...              % SLAM方法：gmapping, hector, cartographer
            'particleCount', 100, ...              % 粒子数量
            'resampleThreshold', 0.5, ...          % 重采样阈值
            'motionModel', 'differential', ...     % 运动模型
            'sensorModel', 'likelihood', ...       % 传感器模型
            'loopClosureEnabled', true, ...        % 回环检测使能
            'loopClosureThreshold', 0.8 ...        % 回环检测阈值
        );
        
        % 地图更新参数
        updateParams = struct(...
            'occupancyUpdateMethod', 'log_odds', ... % 占用更新方法
            'freeSpaceProb', 0.3, ...              % 自由空间概率
            'occupiedSpaceProb', 0.7, ...          % 占用空间概率
            'unknownSpaceProb', 0.5, ...           % 未知空间概率
            'inflationRadius', 0.2, ...            % 膨胀半径 (m)
            'costScalingFactor', 10, ...           % 代价缩放因子
            'lethalCost', 100 ...                  % 致命代价值
        );
        
        % 地图滤波参数
        filterParams = struct(...
            'medianFilterSize', 3, ...             % 中值滤波器大小
            'gaussianFilterSigma', 1.0, ...        % 高斯滤波器标准差
            'morphologyKernelSize', 3, ...         % 形态学核大小
            'noiseThreshold', 0.1, ...             % 噪声阈值
            'edgePreservation', true ...           % 边缘保持
        );
        
        % 地图历史
        mapHistory = struct(...
            'maps', {{}}, ...                      % 历史地图
            'timestamps', [], ...                  % 时间戳
            'maxHistorySize', 50, ...              % 最大历史大小
            'compressionEnabled', true ...         % 压缩使能
        );
        
        % 地图特征
        mapFeatures = struct(...
            'landmarks', [], ...                   % 地标
            'corridors', [], ...                   % 走廊
            'rooms', [], ...                       % 房间
            'doors', [], ...                       % 门
            'obstacles', [], ...                   % 障碍物
            'freeAreas', [] ...                    % 自由区域
        );
        
        % 不确定性地图
        uncertaintyMap = [];
        
        % 置信度地图
        confidenceMap = [];
        
        % 动态对象跟踪
        dynamicObjects = struct(...
            'objects', {{}}, ...                   % 动态对象列表
            'trackingEnabled', true, ...           % 跟踪使能
            'maxTrackingTime', 10.0, ...           % 最大跟踪时间 (s)
            'velocityThreshold', 0.1 ...           % 速度阈值 (m/s)
        );
        
        % 性能监控
        performanceMetrics = struct(...
            'mapUpdateRate', 0, ...                % 地图更新速率 (Hz)
            'averageUpdateTime', 0, ...            % 平均更新时间 (ms)
            'maxUpdateTime', 0, ...                % 最大更新时间 (ms)
            'memoryUsage', 0, ...                  % 内存使用量 (MB)
            'mapQuality', 0, ...                   % 地图质量评分
            'totalUpdates', 0 ...                  % 总更新次数
        );
        
        % 状态管理
        processorState = struct(...
            'isRunning', false, ...                % 运行状态
            'currentMode', 'mapping', ...          % 当前模式：mapping, localization, slam
            'lastUpdateTime', 0, ...               % 最后更新时间
            'mapInitialized', false, ...           % 地图初始化状态
            'errorState', false ...                % 错误状态
        );
        
        % 日志记录
        logger = [];
        logLevel = 'INFO';
    end
    
    methods (Access = public)
        function obj = EnvironmentMapProcessor(config)
            % 构造函数
            if nargin > 0 && isstruct(config)
                obj.updateConfiguration(config);
            end
            
            obj.initializeMaps();
            obj.initializeFilters();
            
            obj.logMessage('INFO', 'EnvironmentMapProcessor initialized successfully');
        end
        
        function success = startMapping(obj)
            % 启动地图构建
            try
                obj.processorState.isRunning = true;
                obj.processorState.currentMode = 'mapping';
                obj.processorState.lastUpdateTime = now;
                obj.processorState.errorState = false;
                
                if ~obj.processorState.mapInitialized
                    obj.initializeMaps();
                    obj.processorState.mapInitialized = true;
                end
                
                obj.logMessage('INFO', 'Map processing started in mapping mode');
                success = true;
            catch ME
                obj.logMessage('ERROR', ['Failed to start mapping: ' ME.message]);
                success = false;
            end
        end
        
        function success = stopMapping(obj)
            % 停止地图构建
            try
                obj.processorState.isRunning = false;
                obj.saveMapToHistory();
                
                obj.logMessage('INFO', 'Map processing stopped');
                success = true;
            catch ME
                obj.logMessage('ERROR', ['Failed to stop mapping: ' ME.message]);
                success = false;
            end
        end
        
        function success = updateMapWithSensorData(obj, sensorData, robotPose)
            % 使用传感器数据更新地图
            startTime = tic;
            
            try
                if ~obj.processorState.isRunning
                    success = false;
                    return;
                end
                
                % 处理激光雷达数据
                if isfield(sensorData, 'lidar') && ~isempty(sensorData.lidar)
                    obj.updateMapWithLidar(sensorData.lidar, robotPose);
                end
                
                % 处理摄像头数据
                if isfield(sensorData, 'camera') && ~isempty(sensorData.camera)
                    obj.updateMapWithCamera(sensorData.camera, robotPose);
                end
                
                % 处理超声波数据
                if isfield(sensorData, 'ultrasonic') && ~isempty(sensorData.ultrasonic)
                    obj.updateMapWithUltrasonic(sensorData.ultrasonic, robotPose);
                end
                
                % 模糊环境处理
                if obj.fuzzyParams.enabled
                    obj.processFuzzyEnvironment();
                end
                
                % 地图后处理
                obj.postProcessMap();
                
                % 更新动态对象
                if obj.dynamicObjects.trackingEnabled
                    obj.updateDynamicObjects(sensorData, robotPose);
                end
                
                % 更新性能指标
                updateTime = toc(startTime) * 1000; % ms
                obj.updatePerformanceMetrics(updateTime);
                
                obj.logMessage('DEBUG', ['Map updated in ' num2str(updateTime) 'ms']);
                success = true;
                
            catch ME
                obj.logMessage('ERROR', ['Map update failed: ' ME.message]);
                obj.performanceMetrics.errorCount = obj.performanceMetrics.errorCount + 1;
                success = false;
            end
        end
        
        function occupancyValue = getOccupancyValue(obj, x, y)
            % 获取指定位置的占用值
            if isempty(obj.occupancyGrid)
                occupancyValue = 0.5; % 未知
                return;
            end
            
            % 世界坐标转换为栅格坐标
            [gridX, gridY] = obj.worldToGrid(x, y);
            
            % 检查边界
            if gridX < 1 || gridX > size(obj.occupancyGrid, 2) || ...
               gridY < 1 || gridY > size(obj.occupancyGrid, 1)
                occupancyValue = 0.5; % 边界外视为未知
                return;
            end
            
            occupancyValue = obj.occupancyGrid(gridY, gridX);
        end
        
        function costValue = getCostValue(obj, x, y)
            % 获取指定位置的代价值
            if isempty(obj.costMap)
                costValue = 0;
                return;
            end
            
            % 世界坐标转换为栅格坐标
            [gridX, gridY] = obj.worldToGrid(x, y);
            
            % 检查边界
            if gridX < 1 || gridX > size(obj.costMap, 2) || ...
               gridY < 1 || gridY > size(obj.costMap, 1)
                costValue = obj.updateParams.lethalCost; % 边界外视为致命
                return;
            end
            
            costValue = obj.costMap(gridY, gridX);
        end
        
        function uncertaintyValue = getUncertaintyValue(obj, x, y)
            % 获取指定位置的不确定性值
            if isempty(obj.uncertaintyMap)
                uncertaintyValue = 1.0; % 最大不确定性
                return;
            end
            
            % 世界坐标转换为栅格坐标
            [gridX, gridY] = obj.worldToGrid(x, y);
            
            % 检查边界
            if gridX < 1 || gridX > size(obj.uncertaintyMap, 2) || ...
               gridY < 1 || gridY > size(obj.uncertaintyMap, 1)
                uncertaintyValue = 1.0;
                return;
            end
            
            uncertaintyValue = obj.uncertaintyMap(gridY, gridX);
        end
        
        function mapData = getMapData(obj, mapType)
            % 获取地图数据
            if nargin < 2
                mapType = 'occupancy';
            end
            
            switch mapType
                case 'occupancy'
                    mapData = obj.occupancyGrid;
                case 'cost'
                    mapData = obj.costMap;
                case 'semantic'
                    mapData = obj.semanticMap;
                case 'uncertainty'
                    mapData = obj.uncertaintyMap;
                case 'confidence'
                    mapData = obj.confidenceMap;
                otherwise
                    mapData = obj.occupancyGrid;
            end
        end
        
        function features = extractMapFeatures(obj)
            % 提取地图特征
            try
                features = struct();
                
                if isempty(obj.occupancyGrid)
                    return;
                end
                
                % 提取障碍物
                obstacles = obj.extractObstacles();
                features.obstacles = obstacles;
                
                % 提取自由区域
                freeAreas = obj.extractFreeAreas();
                features.freeAreas = freeAreas;
                
                % 提取走廊
                corridors = obj.extractCorridors();
                features.corridors = corridors;
                
                % 提取房间
                rooms = obj.extractRooms();
                features.rooms = rooms;
                
                % 提取地标
                landmarks = obj.extractLandmarks();
                features.landmarks = landmarks;
                
                % 更新内部特征存储
                obj.mapFeatures = features;
                
                obj.logMessage('DEBUG', 'Map features extracted successfully');
                
            catch ME
                obj.logMessage('ERROR', ['Feature extraction failed: ' ME.message]);
                features = struct();
            end
        end
        
        function success = saveMap(obj, filename, mapType)
            % 保存地图到文件
            if nargin < 3
                mapType = 'occupancy';
            end
            
            try
                mapData = obj.getMapData(mapType);
                
                if isempty(mapData)
                    obj.logMessage('WARNING', 'No map data to save');
                    success = false;
                    return;
                end
                
                % 创建保存结构
                saveStruct = struct();
                saveStruct.mapData = mapData;
                saveStruct.mapConfig = obj.mapConfig;
                saveStruct.timestamp = datetime('now');
                saveStruct.mapType = mapType;
                saveStruct.features = obj.mapFeatures;
                
                % 保存到文件
                save(filename, 'saveStruct');
                
                obj.logMessage('INFO', ['Map saved to: ' filename]);
                success = true;
                
            catch ME
                obj.logMessage('ERROR', ['Failed to save map: ' ME.message]);
                success = false;
            end
        end
        
        function success = loadMap(obj, filename)
            % 从文件加载地图
            try
                if ~exist(filename, 'file')
                    obj.logMessage('ERROR', ['Map file not found: ' filename]);
                    success = false;
                    return;
                end
                
                % 加载文件
                loadedData = load(filename);
                
                if ~isfield(loadedData, 'saveStruct')
                    obj.logMessage('ERROR', 'Invalid map file format');
                    success = false;
                    return;
                end
                
                saveStruct = loadedData.saveStruct;
                
                % 恢复地图数据
                switch saveStruct.mapType
                    case 'occupancy'
                        obj.occupancyGrid = saveStruct.mapData;
                    case 'cost'
                        obj.costMap = saveStruct.mapData;
                    case 'semantic'
                        obj.semanticMap = saveStruct.mapData;
                end
                
                % 恢复配置
                if isfield(saveStruct, 'mapConfig')
                    obj.mapConfig = saveStruct.mapConfig;
                end
                
                % 恢复特征
                if isfield(saveStruct, 'features')
                    obj.mapFeatures = saveStruct.features;
                end
                
                obj.processorState.mapInitialized = true;
                
                obj.logMessage('INFO', ['Map loaded from: ' filename]);
                success = true;
                
            catch ME
                obj.logMessage('ERROR', ['Failed to load map: ' ME.message]);
                success = false;
            end
        end
        
        function mergedMap = mergeMaps(obj, otherMaps, mergeMethod)
            % 合并多个地图
            if nargin < 3
                mergeMethod = 'average';
            end
            
            try
                if isempty(otherMaps)
                    mergedMap = obj.occupancyGrid;
                    return;
                end
                
                % 确保所有地图尺寸一致
                maps = {obj.occupancyGrid};
                for i = 1:length(otherMaps)
                    if isequal(size(otherMaps{i}), size(obj.occupancyGrid))
                        maps{end+1} = otherMaps{i};
                    else
                        obj.logMessage('WARNING', ['Map ' num2str(i) ' size mismatch, skipping']);
                    end
                end
                
                % 执行合并
                switch mergeMethod
                    case 'average'
                        mergedMap = obj.averageMerge(maps);
                    case 'maximum'
                        mergedMap = obj.maximumMerge(maps);
                    case 'minimum'
                        mergedMap = obj.minimumMerge(maps);
                    case 'weighted'
                        mergedMap = obj.weightedMerge(maps);
                    otherwise
                        mergedMap = obj.averageMerge(maps);
                end
                
                obj.logMessage('INFO', ['Maps merged using ' mergeMethod ' method']);
                
            catch ME
                obj.logMessage('ERROR', ['Map merging failed: ' ME.message]);
                mergedMap = obj.occupancyGrid;
            end
        end
        
        function quality = assessMapQuality(obj)
            % 评估地图质量
            try
                if isempty(obj.occupancyGrid)
                    quality = 0;
                    return;
                end
                
                % 计算已知区域比例
                knownRatio = sum(obj.occupancyGrid(:) ~= 0.5) / numel(obj.occupancyGrid);
                
                % 计算地图连通性
                connectivity = obj.calculateConnectivity();
                
                % 计算地图一致性
                consistency = obj.calculateConsistency();
                
                % 计算特征丰富度
                featureRichness = obj.calculateFeatureRichness();
                
                % 综合质量评分
                quality = 0.3 * knownRatio + 0.3 * connectivity + ...
                         0.2 * consistency + 0.2 * featureRichness;
                
                obj.performanceMetrics.mapQuality = quality;
                
            catch ME
                obj.logMessage('ERROR', ['Map quality assessment failed: ' ME.message]);
                quality = 0;
            end
        end
        
        function metrics = getPerformanceMetrics(obj)
            % 获取性能指标
            metrics = obj.performanceMetrics;
            metrics.mapQuality = obj.assessMapQuality();
        end
        
        function status = getProcessorStatus(obj)
            % 获取处理器状态
            status = obj.processorState;
            status.mapSize = size(obj.occupancyGrid);
            status.memoryUsage = obj.calculateMemoryUsage();
        end
        
        function updateConfiguration(obj, newConfig)
            % 更新配置参数
            if isstruct(newConfig)
                % 更新地图配置
                if isfield(newConfig, 'mapConfig')
                    obj.updateStructFields(obj.mapConfig, newConfig.mapConfig);
                end
                
                % 更新模糊参数
                if isfield(newConfig, 'fuzzyParams')
                    obj.updateStructFields(obj.fuzzyParams, newConfig.fuzzyParams);
                end
                
                % 更新SLAM参数
                if isfield(newConfig, 'slamParams')
                    obj.updateStructFields(obj.slamParams, newConfig.slamParams);
                end
                
                % 更新更新参数
                if isfield(newConfig, 'updateParams')
                    obj.updateStructFields(obj.updateParams, newConfig.updateParams);
                end
                
                obj.logMessage('INFO', 'Configuration updated successfully');
            end
        end
        
        function reset(obj)
            % 重置处理器
            obj.initializeMaps();
            obj.resetPerformanceMetrics();
            obj.processorState.errorState = false;
            obj.processorState.mapInitialized = false;
            obj.processorState.lastUpdateTime = now;
            
            obj.logMessage('INFO', 'EnvironmentMapProcessor reset completed');
        end
    end
    
    methods (Access = private)
        function initializeMaps(obj)
            % 初始化地图
            mapHeight = obj.mapConfig.mapSize(2);
            mapWidth = obj.mapConfig.mapSize(1);
            
            % 初始化占用栅格地图（0.5表示未知）
            obj.occupancyGrid = ones(mapHeight, mapWidth) * obj.updateParams.unknownSpaceProb;
            
            % 初始化代价地图
            obj.costMap = zeros(mapHeight, mapWidth);
            
            % 初始化语义地图
            obj.semanticMap = zeros(mapHeight, mapWidth);
            
            % 初始化不确定性地图
            obj.uncertaintyMap = ones(mapHeight, mapWidth);
            
            % 初始化置信度地图
            obj.confidenceMap = zeros(mapHeight, mapWidth);
        end
        
        function initializeFilters(obj)
            % 初始化滤波器
            % 这里可以初始化各种地图滤波器
        end
        
        function updateMapWithLidar(obj, lidarData, robotPose)
            % 使用激光雷达数据更新地图
            if isempty(lidarData.ranges) || isempty(lidarData.angles)
                return;
            end
            
            % 机器人位置转换为栅格坐标
            [robotGridX, robotGridY] = obj.worldToGrid(robotPose.x, robotPose.y);
            
            % 处理每个激光点
            for i = 1:length(lidarData.ranges)
                range = lidarData.ranges(i);
                angle = lidarData.angles(i) + robotPose.theta;
                
                % 跳过无效数据
                if isnan(range) || isinf(range) || ...
                   range < obj.mapConfig.minRange || range > obj.mapConfig.maxRange
                    continue;
                end
                
                % 计算激光点的世界坐标
                endX = robotPose.x + range * cos(angle);
                endY = robotPose.y + range * sin(angle);
                
                % 转换为栅格坐标
                [endGridX, endGridY] = obj.worldToGrid(endX, endY);
                
                % 使用Bresenham算法获取射线路径
                [rayX, rayY] = obj.bresenhamLine(robotGridX, robotGridY, endGridX, endGridY);
                
                % 更新射线路径上的自由空间
                for j = 1:length(rayX)-1
                    if obj.isValidGridCell(rayX(j), rayY(j))
                        obj.updateOccupancyCell(rayX(j), rayY(j), obj.updateParams.freeSpaceProb);
                    end
                end
                
                % 更新终点的占用状态
                if obj.isValidGridCell(endGridX, endGridY)
                    obj.updateOccupancyCell(endGridX, endGridY, obj.updateParams.occupiedSpaceProb);
                end
            end
        end
        
        function updateMapWithCamera(obj, cameraData, robotPose)
            % 使用摄像头数据更新地图
            if isempty(cameraData.objects)
                return;
            end
            
            % 处理检测到的对象
            for i = 1:length(cameraData.objects)
                object = cameraData.objects(i);
                
                % 估计对象的世界坐标（需要深度信息）
                if isfield(object, 'depth') && ~isempty(object.depth)
                    % 使用深度信息计算世界坐标
                    objectX = robotPose.x + object.depth * cos(robotPose.theta);
                    objectY = robotPose.y + object.depth * sin(robotPose.theta);
                    
                    % 转换为栅格坐标
                    [gridX, gridY] = obj.worldToGrid(objectX, objectY);
                    
                    % 更新占用状态
                    if obj.isValidGridCell(gridX, gridY)
                        obj.updateOccupancyCell(gridX, gridY, obj.updateParams.occupiedSpaceProb);
                        
                        % 更新语义信息
                        if ~isempty(obj.semanticMap)
                            obj.updateSemanticCell(gridX, gridY, object.type);
                        end
                    end
                end
            end
        end
        
        function updateMapWithUltrasonic(obj, ultrasonicData, robotPose)
            % 使用超声波数据更新地图
            if ~isfield(ultrasonicData, 'distance') || isempty(ultrasonicData.distance)
                return;
            end
            
            distance = ultrasonicData.distance;
            
            % 跳过无效数据
            if isnan(distance) || isinf(distance) || ...
               distance < obj.mapConfig.minRange || distance > obj.mapConfig.maxRange
                return;
            end
            
            % 假设超声波传感器朝前
            angle = robotPose.theta;
            
            % 计算障碍物位置
            obstacleX = robotPose.x + distance * cos(angle);
            obstacleY = robotPose.y + distance * sin(angle);
            
            % 转换为栅格坐标
            [gridX, gridY] = obj.worldToGrid(obstacleX, obstacleY);
            
            % 更新占用状态
            if obj.isValidGridCell(gridX, gridY)
                obj.updateOccupancyCell(gridX, gridY, obj.updateParams.occupiedSpaceProb);
            end
        end
        
        function processFuzzyEnvironment(obj)
            % 处理模糊环境
            if isempty(obj.occupancyGrid) || isempty(obj.uncertaintyMap)
                return;
            end
            
            % 空间平滑
            if obj.fuzzyParams.spatialSmoothing
                obj.applySpatialSmoothing();
            end
            
            % 时间平滑
            if obj.fuzzyParams.temporalSmoothing
                obj.applyTemporalSmoothing();
            end
            
            % 更新不确定性地图
            obj.updateUncertaintyMap();
            
            % 更新置信度地图
            obj.updateConfidenceMap();
        end
        
        function applySpatialSmoothing(obj)
            % 应用空间平滑
            kernelSize = round(obj.fuzzyParams.fuzzyRadius / obj.mapConfig.resolution);
            if kernelSize < 1
                kernelSize = 1;
            end
            
            % 创建高斯核
            kernel = fspecial('gaussian', 2*kernelSize+1, kernelSize/2);
            
            % 对占用栅格地图进行平滑
            obj.occupancyGrid = imfilter(obj.occupancyGrid, kernel, 'same', 'replicate');
            
            % 确保值在有效范围内
            obj.occupancyGrid = max(0, min(1, obj.occupancyGrid));
        end
        
        function applyTemporalSmoothing(obj)
            % 应用时间平滑
            if length(obj.mapHistory.maps) < 2
                return;
            end
            
            % 获取历史地图
            previousMap = obj.mapHistory.maps{end};
            
            % 时间衰减
            decayFactor = obj.fuzzyParams.confidenceDecay;
            
            % 融合当前地图和历史地图
            obj.occupancyGrid = decayFactor * obj.occupancyGrid + ...
                               (1 - decayFactor) * previousMap;
        end
        
        function updateUncertaintyMap(obj)
            % 更新不确定性地图
            % 基于占用概率的不确定性
            uncertainty = 2 * abs(obj.occupancyGrid - 0.5);
            uncertainty = 1 - uncertainty; % 反转，使0.5附近不确定性最高
            
            obj.uncertaintyMap = uncertainty;
        end
        
        function updateConfidenceMap(obj)
            % 更新置信度地图
            % 置信度与不确定性相反
            obj.confidenceMap = 1 - obj.uncertaintyMap;
        end
        
        function postProcessMap(obj)
            % 地图后处理
            % 中值滤波去除噪声
            if obj.filterParams.medianFilterSize > 1
                obj.occupancyGrid = medfilt2(obj.occupancyGrid, ...
                    [obj.filterParams.medianFilterSize, obj.filterParams.medianFilterSize]);
            end
            
            % 形态学操作
            if obj.filterParams.morphologyKernelSize > 1
                se = strel('disk', obj.filterParams.morphologyKernelSize);
                
                % 开运算去除小噪声
                binaryMap = obj.occupancyGrid > 0.6;
                binaryMap = imopen(binaryMap, se);
                
                % 闭运算填充小洞
                binaryMap = imclose(binaryMap, se);
                
                % 更新占用地图
                obj.occupancyGrid(binaryMap) = 0.8;
                obj.occupancyGrid(~binaryMap & obj.occupancyGrid > 0.6) = 0.2;
            end
            
            % 更新代价地图
            obj.updateCostMap();
        end
        
        function updateCostMap(obj)
            % 更新代价地图
            if isempty(obj.occupancyGrid)
                return;
            end
            
            % 基于占用概率计算基础代价
            obj.costMap = obj.occupancyGrid * obj.updateParams.costScalingFactor;
            
            % 障碍物膨胀
            inflationRadius = round(obj.updateParams.inflationRadius / obj.mapConfig.resolution);
            if inflationRadius > 0
                % 创建膨胀核
                [X, Y] = meshgrid(-inflationRadius:inflationRadius, -inflationRadius:inflationRadius);
                inflationKernel = sqrt(X.^2 + Y.^2) <= inflationRadius;
                
                % 找到障碍物
                obstacles = obj.occupancyGrid > 0.6;
                
                % 膨胀障碍物
                inflatedObstacles = imdilate(obstacles, inflationKernel);
                
                % 设置膨胀区域的代价
                obj.costMap(inflatedObstacles) = obj.updateParams.lethalCost;
            end
        end
        
        function updateDynamicObjects(obj, sensorData, robotPose)
            % 更新动态对象
            currentTime = now;
            
            % 检测新的动态对象
            if isfield(sensorData, 'camera') && ~isempty(sensorData.camera.objects)
                for i = 1:length(sensorData.camera.objects)
                    object = sensorData.camera.objects(i);
                    
                    % 检查是否为动态对象
                    if obj.isDynamicObject(object)
                        obj.addOrUpdateDynamicObject(object, robotPose, currentTime);
                    end
                end
            end
            
            % 清理过期的动态对象
            obj.cleanupExpiredDynamicObjects(currentTime);
        end
        
        function isDynamic = isDynamicObject(obj, object)
            % 判断是否为动态对象
            % 简化实现：基于对象类型
            dynamicTypes = {'person', 'car', 'robot', 'animal'};
            isDynamic = any(strcmp(object.type, dynamicTypes));
        end
        
        function addOrUpdateDynamicObject(obj, object, robotPose, currentTime)
            % 添加或更新动态对象
            % 简化实现
            newObject = struct();
            newObject.type = object.type;
            newObject.position = [robotPose.x, robotPose.y]; % 简化位置计算
            newObject.timestamp = currentTime;
            newObject.velocity = [0, 0]; % 需要通过历史位置计算
            
            obj.dynamicObjects.objects{end+1} = newObject;
        end
        
        function cleanupExpiredDynamicObjects(obj, currentTime)
            % 清理过期的动态对象
            validObjects = {};
            
            for i = 1:length(obj.dynamicObjects.objects)
                object = obj.dynamicObjects.objects{i};
                timeDiff = (currentTime - object.timestamp) * 24 * 3600; % 秒
                
                if timeDiff < obj.dynamicObjects.maxTrackingTime
                    validObjects{end+1} = object;
                end
            end
            
            obj.dynamicObjects.objects = validObjects;
        end
        
        function updateOccupancyCell(obj, gridX, gridY, probability)
            % 更新单个栅格的占用概率
            if ~obj.isValidGridCell(gridX, gridY)
                return;
            end
            
            switch obj.updateParams.occupancyUpdateMethod
                case 'log_odds'
                    % 对数几率更新
                    currentProb = obj.occupancyGrid(gridY, gridX);
                    currentLogOdds = log(currentProb / (1 - currentProb));
                    newLogOdds = log(probability / (1 - probability));
                    
                    updatedLogOdds = currentLogOdds + newLogOdds;
                    updatedProb = exp(updatedLogOdds) / (1 + exp(updatedLogOdds));
                    
                    obj.occupancyGrid(gridY, gridX) = max(0.01, min(0.99, updatedProb));
                    
                case 'bayesian'
                    % 贝叶斯更新
                    currentProb = obj.occupancyGrid(gridY, gridX);
                    updatedProb = (probability * currentProb) / ...
                        (probability * currentProb + (1 - probability) * (1 - currentProb));
                    
                    obj.occupancyGrid(gridY, gridX) = max(0.01, min(0.99, updatedProb));
                    
                otherwise
                    % 简单平均
                    alpha = 0.1;
                    obj.occupancyGrid(gridY, gridX) = ...
                        alpha * probability + (1 - alpha) * obj.occupancyGrid(gridY, gridX);
            end
        end
        
        function updateSemanticCell(obj, gridX, gridY, objectType)
            % 更新语义信息
            if ~obj.isValidGridCell(gridX, gridY) || isempty(obj.semanticMap)
                return;
            end
            
            % 简化的语义编码
            semanticValue = obj.encodeSemanticType(objectType);
            obj.semanticMap(gridY, gridX) = semanticValue;
        end
        
        function value = encodeSemanticType(obj, objectType)
            % 编码语义类型
            semanticTypes = {'unknown', 'wall', 'door', 'furniture', 'person', 'robot'};
            
            idx = find(strcmp(objectType, semanticTypes), 1);
            if isempty(idx)
                value = 1; % unknown
            else
                value = idx;
            end
        end
        
        function [gridX, gridY] = worldToGrid(obj, worldX, worldY)
            % 世界坐标转换为栅格坐标
            gridX = round((worldX - obj.mapConfig.origin(1)) / obj.mapConfig.resolution) + 1;
            gridY = round((worldY - obj.mapConfig.origin(2)) / obj.mapConfig.resolution) + 1;
        end
        
        function [worldX, worldY] = gridToWorld(obj, gridX, gridY)
            % 栅格坐标转换为世界坐标
            worldX = (gridX - 1) * obj.mapConfig.resolution + obj.mapConfig.origin(1);
            worldY = (gridY - 1) * obj.mapConfig.resolution + obj.mapConfig.origin(2);
        end
        
        function valid = isValidGridCell(obj, gridX, gridY)
            % 检查栅格坐标是否有效
            valid = gridX >= 1 && gridX <= obj.mapConfig.mapSize(1) && ...
                   gridY >= 1 && gridY <= obj.mapConfig.mapSize(2);
        end
        
        function [x, y] = bresenhamLine(obj, x0, y0, x1, y1)
            % Bresenham直线算法
            dx = abs(x1 - x0);
            dy = abs(y1 - y0);
            
            if x0 < x1
                sx = 1;
            else
                sx = -1;
            end
            
            if y0 < y1
                sy = 1;
            else
                sy = -1;
            end
            
            err = dx - dy;
            
            x = [];
            y = [];
            
            while true
                x(end+1) = x0;
                y(end+1) = y0;
                
                if x0 == x1 && y0 == y1
                    break;
                end
                
                e2 = 2 * err;
                
                if e2 > -dy
                    err = err - dy;
                    x0 = x0 + sx;
                end
                
                if e2 < dx
                    err = err + dx;
                    y0 = y0 + sy;
                end
            end
        end
        
        function obstacles = extractObstacles(obj)
            % 提取障碍物
            obstacles = [];
            
            % 找到占用的栅格
            occupiedCells = obj.occupancyGrid > 0.6;
            
            % 连通域分析
            [labeledMap, numObjects] = bwlabel(occupiedCells);
            
            for i = 1:numObjects
                objectMask = labeledMap == i;
                props = regionprops(objectMask, 'BoundingBox', 'Centroid', 'Area');
                
                if props.Area > 10 % 最小面积阈值
                    obstacle = struct();
                    obstacle.id = i;
                    obstacle.boundingBox = props.BoundingBox;
                    obstacle.centroid = props.Centroid;
                    obstacle.area = props.Area;
                    obstacle.type = 'obstacle';
                    
                    obstacles(end+1) = obstacle;
                end
            end
        end
        
        function freeAreas = extractFreeAreas(obj)
            % 提取自由区域
            freeAreas = [];
            
            % 找到自由的栅格
            freeCells = obj.occupancyGrid < 0.4;
            
            % 连通域分析
            [labeledMap, numAreas] = bwlabel(freeCells);
            
            for i = 1:numAreas
                areaMask = labeledMap == i;
                props = regionprops(areaMask, 'BoundingBox', 'Centroid', 'Area');
                
                if props.Area > 100 % 最小面积阈值
                    freeArea = struct();
                    freeArea.id = i;
                    freeArea.boundingBox = props.BoundingBox;
                    freeArea.centroid = props.Centroid;
                    freeArea.area = props.Area;
                    freeArea.type = 'free_area';
                    
                    freeAreas(end+1) = freeArea;
                end
            end
        end
        
        function corridors = extractCorridors(obj)
            % 提取走廊
            corridors = [];
            
            % 简化的走廊检测
            % 这里可以实现更复杂的走廊检测算法
        end
        
        function rooms = extractRooms(obj)
            % 提取房间
            rooms = [];
            
            % 简化的房间检测
            % 这里可以实现更复杂的房间检测算法
        end
        
        function landmarks = extractLandmarks(obj)
            % 提取地标
            landmarks = [];
            
            % 简化的地标检测
            % 这里可以实现更复杂的地标检测算法
        end
        
        function connectivity = calculateConnectivity(obj)
            % 计算地图连通性
            if isempty(obj.occupancyGrid)
                connectivity = 0;
                return;
            end
            
            % 找到自由空间
            freeSpace = obj.occupancyGrid < 0.4;
            
            % 计算连通域
            [~, numComponents] = bwlabel(freeSpace);
            
            % 连通性 = 1 / 连通域数量（归一化）
            connectivity = 1 / max(1, numComponents);
        end
        
        function consistency = calculateConsistency(obj)
            % 计算地图一致性
            if length(obj.mapHistory.maps) < 2
                consistency = 1.0;
                return;
            end
            
            % 与历史地图比较
            previousMap = obj.mapHistory.maps{end};
            
            % 计算差异
            diff = abs(obj.occupancyGrid - previousMap);
            consistency = 1 - mean(diff(:));
        end
        
        function richness = calculateFeatureRichness(obj)
            % 计算特征丰富度
            richness = 0;
            
            % 计算障碍物数量
            obstacles = obj.extractObstacles();
            richness = richness + length(obstacles) * 0.1;
            
            % 计算自由区域数量
            freeAreas = obj.extractFreeAreas();
            richness = richness + length(freeAreas) * 0.05;
            
            % 归一化
            richness = min(richness, 1.0);
        end
        
        function memoryUsage = calculateMemoryUsage(obj)
            % 计算内存使用量
            info = whos('obj');
            memoryUsage = info.bytes / (1024 * 1024); % MB
        end
        
        function saveMapToHistory(obj)
            % 保存地图到历史
            if obj.mapHistory.compressionEnabled
                % 压缩地图数据
                compressedMap = obj.compressMap(obj.occupancyGrid);
                obj.mapHistory.maps{end+1} = compressedMap;
            else
                obj.mapHistory.maps{end+1} = obj.occupancyGrid;
            end
            
            obj.mapHistory.timestamps(end+1) = now;
            
            % 检查历史大小限制
            if length(obj.mapHistory.maps) > obj.mapHistory.maxHistorySize
                obj.mapHistory.maps(1) = [];
                obj.mapHistory.timestamps(1) = [];
            end
        end
        
        function compressedMap = compressMap(obj, mapData)
            % 压缩地图数据
            % 简化实现：量化到更少的级别
            compressedMap = round(mapData * 10) / 10;
        end
        
        function mergedMap = averageMerge(obj, maps)
            % 平均合并
            mergedMap = zeros(size(maps{1}));
            
            for i = 1:length(maps)
                mergedMap = mergedMap + maps{i};
            end
            
            mergedMap = mergedMap / length(maps);
        end
        
        function mergedMap = maximumMerge(obj, maps)
            % 最大值合并
            mergedMap = maps{1};
            
            for i = 2:length(maps)
                mergedMap = max(mergedMap, maps{i});
            end
        end
        
        function mergedMap = minimumMerge(obj, maps)
            % 最小值合并
            mergedMap = maps{1};
            
            for i = 2:length(maps)
                mergedMap = min(mergedMap, maps{i});
            end
        end
        
        function mergedMap = weightedMerge(obj, maps)
            % 加权合并
            weights = ones(1, length(maps)) / length(maps); % 等权重
            mergedMap = zeros(size(maps{1}));
            
            for i = 1:length(maps)
                mergedMap = mergedMap + weights(i) * maps{i};
            end
        end
        
        function updatePerformanceMetrics(obj, updateTime)
            % 更新性能指标
            obj.performanceMetrics.totalUpdates = obj.performanceMetrics.totalUpdates + 1;
            
            % 更新时间统计
            if updateTime > obj.performanceMetrics.maxUpdateTime
                obj.performanceMetrics.maxUpdateTime = updateTime;
            end
            
            % 计算平均更新时间
            alpha = 0.1;
            obj.performanceMetrics.averageUpdateTime = ...
                alpha * updateTime + (1 - alpha) * obj.performanceMetrics.averageUpdateTime;
            
            % 计算更新速率
            currentTime = now;
            if obj.processorState.lastUpdateTime > 0
                deltaTime = (currentTime - obj.processorState.lastUpdateTime) * 24 * 3600;
                if deltaTime > 0
                    obj.performanceMetrics.mapUpdateRate = 1 / deltaTime;
                end
            end
            
            obj.processorState.lastUpdateTime = currentTime;
        end
        
        function resetPerformanceMetrics(obj)
            % 重置性能指标
            obj.performanceMetrics.mapUpdateRate = 0;
            obj.performanceMetrics.averageUpdateTime = 0;
            obj.performanceMetrics.maxUpdateTime = 0;
            obj.performanceMetrics.memoryUsage = 0;
            obj.performanceMetrics.mapQuality = 0;
            obj.performanceMetrics.totalUpdates = 0;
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
        
        function logMessage(obj, level, message)
            % 记录日志消息
            timestamp = datestr(now, 'yyyy-mm-dd HH:MM:SS.FFF');
            logEntry = ['[' timestamp '] [' level '] EnvironmentMapProcessor: ' message];
            
            % 输出到命令窗口
            if strcmp(level, 'ERROR') || strcmp(level, 'CRITICAL')
                fprintf(2, '%s\n', logEntry);
            else
                fprintf('%s\n', logEntry);
            end
        end
    end
end