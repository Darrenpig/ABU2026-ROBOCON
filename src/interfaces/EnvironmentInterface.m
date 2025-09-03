classdef EnvironmentInterface < handle
    %ENVIRONMENTINTERFACE 环境感知接口
    %   定义环境感知和地图处理的统一接口
    %   支持模糊环境处理和动态障碍物检测
    
    properties (Access = protected)
        CurrentMap      % 当前环境地图
        SensorData      % 传感器数据缓存
        UncertaintyMap  % 不确定性地图
        DynamicObjects  % 动态对象列表
        Logger          % 日志记录器
        UpdateFrequency % 更新频率 (Hz)
        LastUpdateTime  % 上次更新时间
    end
    
    methods (Abstract)
        % 获取当前地图
        map = getCurrentMap(obj)
        % 输出:
        %   map - EnvironmentMap对象
        
        % 检测障碍物
        obstacles = detectObstacles(obj, sensorData)
        % 输入:
        %   sensorData - 传感器数据结构体
        % 输出:
        %   obstacles - 障碍物列表
        
        % 获取不确定性地图
        uncertaintyMap = getUncertaintyMap(obj)
        % 输出:
        %   uncertaintyMap - 不确定性地图矩阵
    end
    
    methods
        function obj = EnvironmentInterface()
            %ENVIRONMENTINTERFACE 构造函数
            obj.SensorData = struct();
            obj.DynamicObjects = {};
            obj.Logger = [];
            obj.UpdateFrequency = 10; % 默认10Hz
            obj.LastUpdateTime = 0;
        end
        
        function setUpdateFrequency(obj, frequency)
            %SETUPDATEFREQUENCY 设置更新频率
            if frequency > 0 && frequency <= 100
                obj.UpdateFrequency = frequency;
                obj.logInfo(sprintf('Update frequency set to %.1f Hz', frequency));
            else
                obj.logError('Invalid update frequency. Must be between 0 and 100 Hz');
            end
        end
        
        function frequency = getUpdateFrequency(obj)
            %GETUPDATEFREQUENCY 获取当前更新频率
            frequency = obj.UpdateFrequency;
        end
        
        function updateSensorData(obj, sensorType, data)
            %UPDATESENSORDATA 更新传感器数据
            obj.SensorData.(sensorType) = data;
            obj.SensorData.([sensorType '_timestamp']) = now;
        end
        
        function data = getSensorData(obj, sensorType)
            %GETSENSORDATA 获取指定类型的传感器数据
            if isfield(obj.SensorData, sensorType)
                data = obj.SensorData.(sensorType);
            else
                data = [];
                obj.logError(sprintf('Sensor data not found: %s', sensorType));
            end
        end
        
        function isValid = isSensorDataValid(obj, sensorType, maxAge)
            %ISSENSORDATAVALID 检查传感器数据是否有效
            % 输入:
            %   sensorType - 传感器类型
            %   maxAge - 最大数据年龄(秒)
            isValid = false;
            timestampField = [sensorType '_timestamp'];
            
            if isfield(obj.SensorData, timestampField)
                dataAge = (now - obj.SensorData.(timestampField)) * 24 * 3600;
                isValid = dataAge <= maxAge;
            end
        end
        
        function processLidarData(obj, lidarData)
            %PROCESSLIDARDATA 处理激光雷达数据
            % 输入:
            %   lidarData - 激光雷达数据结构体 {ranges, angles, timestamp}
            
            obj.updateSensorData('lidar', lidarData);
            
            % 转换为笛卡尔坐标
            [x, y] = pol2cart(lidarData.angles, lidarData.ranges);
            points = [x(:), y(:)];
            
            % 滤除无效点
            validIdx = ~isinf(lidarData.ranges) & ~isnan(lidarData.ranges) & ...
                      lidarData.ranges > 0.1 & lidarData.ranges < 10; % 10cm到10m范围
            points = points(validIdx, :);
            
            % 更新障碍物信息
            obj.updateObstacleMap(points);
        end
        
        function processCameraData(obj, cameraData)
            %PROCESSCAMERADATA 处理摄像头数据
            % 输入:
            %   cameraData - 摄像头数据结构体 {image, timestamp}
            
            obj.updateSensorData('camera', cameraData);
            
            % 简单的障碍物检测(基于颜色或边缘)
            if ~isempty(cameraData.image)
                obstacles = obj.detectObstaclesFromImage(cameraData.image);
                obj.updateDynamicObjects(obstacles);
            end
        end
        
        function processIMUData(obj, imuData)
            %PROCESSIMUDATA 处理IMU数据
            % 输入:
            %   imuData - IMU数据结构体 {acceleration, gyroscope, magnetometer, timestamp}
            
            obj.updateSensorData('imu', imuData);
            
            % 可用于机器人姿态估计和运动状态判断
        end
        
        function updateObstacleMap(obj, obstaclePoints)
            %UPDATEOBSTACLEMAP 更新障碍物地图
            % 输入:
            %   obstaclePoints - 障碍物点云 [N×2]
            
            if isempty(obj.CurrentMap)
                obj.logError('Current map not initialized');
                return;
            end
            
            % 将点云转换为栅格坐标
            resolution = obj.CurrentMap.resolution;
            origin = obj.CurrentMap.origin;
            
            gridX = round((obstaclePoints(:,1) - origin(1)) / resolution) + 1;
            gridY = round((obstaclePoints(:,2) - origin(2)) / resolution) + 1;
            
            % 确保坐标在地图范围内
            [mapHeight, mapWidth] = size(obj.CurrentMap.occupancyGrid);
            validIdx = gridX > 0 & gridX <= mapWidth & gridY > 0 & gridY <= mapHeight;
            
            gridX = gridX(validIdx);
            gridY = gridY(validIdx);
            
            % 更新占用栅格
            for i = 1:length(gridX)
                obj.CurrentMap.occupancyGrid(gridY(i), gridX(i)) = 1; % 标记为占用
            end
            
            obj.CurrentMap.timestamp = now;
        end
        
        function obstacles = detectObstaclesFromImage(obj, image)
            %DETECTOBSTACLESFROMIMAGE 从图像中检测障碍物
            obstacles = {};
            
            try
                % 转换为灰度图像
                if size(image, 3) == 3
                    grayImage = rgb2gray(image);
                else
                    grayImage = image;
                end
                
                % 边缘检测
                edges = edge(grayImage, 'canny');
                
                % 形态学操作
                se = strel('disk', 3);
                edges = imclose(edges, se);
                
                % 连通区域分析
                cc = bwconncomp(edges);
                stats = regionprops(cc, 'BoundingBox', 'Area', 'Centroid');
                
                % 筛选合适大小的区域作为障碍物
                minArea = 100; % 最小面积阈值
                for i = 1:length(stats)
                    if stats(i).Area > minArea
                        obstacle = struct('Type', 'visual', ...
                                        'Position', stats(i).Centroid, ...
                                        'BoundingBox', stats(i).BoundingBox, ...
                                        'Area', stats(i).Area, ...
                                        'Timestamp', now);
                        obstacles{end+1} = obstacle;
                    end
                end
                
            catch ME
                obj.logError(sprintf('Error in image obstacle detection: %s', ME.message));
            end
        end
        
        function updateDynamicObjects(obj, newObjects)
            %UPDATEDYNAMICOBJECTS 更新动态对象列表
            % 输入:
            %   newObjects - 新检测到的对象列表
            
            currentTime = now;
            objectTimeout = 5 / (24 * 3600); % 5秒超时
            
            % 移除超时的对象
            obj.DynamicObjects = obj.DynamicObjects(...
                cellfun(@(x) (currentTime - x.Timestamp) < objectTimeout, obj.DynamicObjects));
            
            % 添加新对象
            for i = 1:length(newObjects)
                obj.DynamicObjects{end+1} = newObjects{i};
            end
        end
        
        function objects = getDynamicObjects(obj)
            %GETDYNAMICOBJECTS 获取当前动态对象列表
            objects = obj.DynamicObjects;
        end
        
        function updateUncertaintyMap(obj, uncertaintyData)
            %UPDATEUNCERTAINTYMAP 更新不确定性地图
            % 输入:
            %   uncertaintyData - 不确定性数据矩阵
            
            obj.UncertaintyMap = uncertaintyData;
        end
        
        function map = getFusedMap(obj)
            %GETFUSEDMAP 获取融合后的地图(包含不确定性)
            map = obj.CurrentMap;
            
            if ~isempty(obj.UncertaintyMap)
                % 将不确定性信息融合到地图中
                map.uncertaintyMap = obj.UncertaintyMap;
            end
        end
        
        function setLogger(obj, logger)
            %SETLOGGER 设置日志记录器
            obj.Logger = logger;
        end
        
        function logInfo(obj, message)
            %LOGINFO 记录信息日志
            if ~isempty(obj.Logger)
                obj.Logger.info(sprintf('[Environment] %s', message));
            end
        end
        
        function logError(obj, message)
            %LOGERROR 记录错误日志
            if ~isempty(obj.Logger)
                obj.Logger.error(sprintf('[Environment] %s', message));
            end
        end
        
        function shouldUpdate = needsUpdate(obj)
            %NEEDSUPDATE 检查是否需要更新
            currentTime = now;
            timeSinceUpdate = (currentTime - obj.LastUpdateTime) * 24 * 3600;
            shouldUpdate = timeSinceUpdate >= (1 / obj.UpdateFrequency);
        end
        
        function markUpdated(obj)
            %MARKUPDATED 标记已更新
            obj.LastUpdateTime = now;
        end
        
        function reset(obj)
            %RESET 重置环境接口
            obj.SensorData = struct();
            obj.DynamicObjects = {};
            obj.UncertaintyMap = [];
            obj.LastUpdateTime = 0;
            obj.logInfo('Environment interface reset');
        end
    end
end