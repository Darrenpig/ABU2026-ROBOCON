classdef EnvironmentMap < handle
    %ENVIRONMENTMAP 环境地图类
    %   管理ABU2026比赛环境的地图信息，支持静态和动态障碍物
    %   支持模糊环境处理和5cm精度要求
    
    properties
        mapSize         % 地图尺寸 [width, height] (米)
        resolution      % 地图分辨率 (米/像素)
        origin          % 地图原点 [x, y] (米)
        occupancyGrid   % 占用栅格 (0-1, 0=自由, 1=占用)
        uncertaintyGrid % 不确定性栅格 (0-1, 0=确定, 1=不确定)
        dynamicObjects  % 动态对象列表
        staticObstacles % 静态障碍物列表
        safetyMargin    % 安全边距 (米)
        timestamp       % 最后更新时间戳
        metadata        % 地图元数据
    end
    
    properties (Dependent)
        gridSize        % 栅格尺寸 [rows, cols]
        totalCells      % 总栅格数
        occupiedCells   % 占用栅格数
        freeCells       % 自由栅格数
        uncertainCells  % 不确定栅格数
    end
    
    properties (Constant)
        MIN_RESOLUTION = 0.05;  % ABU2026要求的5cm最小分辨率
        MAX_UNCERTAINTY = 0.8;  % 最大不确定性阈值
        SAFETY_MARGIN = 0.1;    % 默认安全边距10cm
    end
    
    methods
        function obj = EnvironmentMap(varargin)
            %ENVIRONMENTMAP 构造函数
            % 支持两种调用方式:
            %   EnvironmentMap(mapSize, resolution, ...)
            %   EnvironmentMap(width, height, resolution, ...)
            % 输入:
            %   mapSize - 地图尺寸 [width, height] (米) 或
            %   width - 地图宽度 (米)
            %   height - 地图高度 (米)
            %   resolution - 分辨率 (米/像素)
            %   可选参数对:
            %     'origin' - 地图原点
            %     'safetyMargin' - 安全边距
            
            % 判断调用方式并解析参数
            if nargin >= 2 && length(varargin{1}) == 2
                % 方式1: EnvironmentMap([width, height], resolution, ...)
                mapSize = varargin{1};
                resolution = varargin{2};
                extraArgs = varargin(3:end);
            elseif nargin >= 3 && isscalar(varargin{1}) && isscalar(varargin{2})
                % 方式2: EnvironmentMap(width, height, resolution, ...)
                mapSize = [varargin{1}, varargin{2}];
                resolution = varargin{3};
                extraArgs = varargin(4:end);
            else
                error('Invalid arguments. Use EnvironmentMap([width, height], resolution) or EnvironmentMap(width, height, resolution)');
            end
            
            % 解析输入参数
            p = inputParser;
            addParameter(p, 'origin', [0, 0], @(x) isnumeric(x) && length(x) == 2);
            addParameter(p, 'safetyMargin', obj.SAFETY_MARGIN, @isnumeric);
            
            parse(p, extraArgs{:});
            
            % 验证参数
            if ~isnumeric(mapSize) || length(mapSize) ~= 2
                error('mapSize must be a numeric array [width, height]');
            end
            if ~isnumeric(resolution) || resolution <= 0
                error('resolution must be a positive number');
            end
            
            % 检查分辨率
            if resolution < obj.MIN_RESOLUTION
                warning('Resolution %.3f is smaller than minimum %.3f. Using minimum.', ...
                    resolution, obj.MIN_RESOLUTION);
                resolution = obj.MIN_RESOLUTION;
            end
            
            % 设置基本属性
            obj.mapSize = mapSize;
            obj.resolution = resolution;
            obj.origin = p.Results.origin;
            obj.safetyMargin = p.Results.safetyMargin;
            obj.timestamp = datetime('now');
            
            % 计算栅格尺寸
            gridRows = ceil(mapSize(2) / resolution);
            gridCols = ceil(mapSize(1) / resolution);
            
            % 初始化栅格
            obj.occupancyGrid = zeros(gridRows, gridCols);      % 全部自由
            obj.uncertaintyGrid = zeros(gridRows, gridCols);    % 全部确定
            
            % 初始化对象列表
            obj.dynamicObjects = {};
            obj.staticObstacles = {};
            
            % 初始化元数据
            obj.metadata = struct(...
                'createdTime', datetime('now'), ...
                'lastUpdateTime', datetime('now'), ...
                'updateCount', 0, ...
                'sensorSources', {{}}, ...
                'coordinateSystem', 'world', ...
                'units', 'meters');
        end
        
        function [row, col] = worldToGrid(obj, worldPos)
            %WORLDTOGRID 世界坐标转栅格坐标
            % 输入:
            %   worldPos - 世界坐标 [x, y]
            % 输出:
            %   row, col - 栅格坐标
            
            relativePos = worldPos - obj.origin;
            col = round(relativePos(1) / obj.resolution) + 1;
            row = round((obj.mapSize(2) - relativePos(2)) / obj.resolution) + 1;
            
            % 边界检查
            row = max(1, min(row, size(obj.occupancyGrid, 1)));
            col = max(1, min(col, size(obj.occupancyGrid, 2)));
        end
        
        function worldPos = gridToWorld(obj, row, col)
            %GRIDTOWORLD 栅格坐标转世界坐标
            % 输入:
            %   row, col - 栅格坐标
            % 输出:
            %   worldPos - 世界坐标 [x, y]
            
            x = (col - 1) * obj.resolution + obj.origin(1);
            y = obj.mapSize(2) - (row - 1) * obj.resolution + obj.origin(2);
            worldPos = [x, y];
        end
        
        function isValid = isValidPosition(obj, worldPos)
            %ISVALIDPOSITION 检查位置是否在地图范围内
            % 输入:
            %   worldPos - 世界坐标 [x, y]
            % 输出:
            %   isValid - 是否有效
            
            relativePos = worldPos - obj.origin;
            isValid = relativePos(1) >= 0 && relativePos(1) <= obj.mapSize(1) && ...
                     relativePos(2) >= 0 && relativePos(2) <= obj.mapSize(2);
        end
        
        function occupancy = getOccupancy(obj, worldPos)
            %GETOCCUPANCY 获取位置的占用概率
            % 输入:
            %   worldPos - 世界坐标 [x, y]
            % 输出:
            %   occupancy - 占用概率 (0-1)
            
            if ~obj.isValidPosition(worldPos)
                occupancy = 1; % 地图外视为占用
                return;
            end
            
            [row, col] = obj.worldToGrid(worldPos);
            occupancy = obj.occupancyGrid(row, col);
        end
        
        function uncertainty = getUncertainty(obj, worldPos)
            %GETUNCERTAINTY 获取位置的不确定性
            % 输入:
            %   worldPos - 世界坐标 [x, y]
            % 输出:
            %   uncertainty - 不确定性 (0-1)
            
            if ~obj.isValidPosition(worldPos)
                uncertainty = 1; % 地图外视为完全不确定
                return;
            end
            
            [row, col] = obj.worldToGrid(worldPos);
            uncertainty = obj.uncertaintyGrid(row, col);
        end
        
        function setOccupancy(obj, worldPos, occupancy)
            %SETOCCUPANCY 设置位置的占用概率
            % 输入:
            %   worldPos - 世界坐标 [x, y] 或 [x, y; x, y; ...]
            %   occupancy - 占用概率 (0-1)
            
            if size(worldPos, 1) == 1
                % 单个位置
                if obj.isValidPosition(worldPos)
                    [row, col] = obj.worldToGrid(worldPos);
                    obj.occupancyGrid(row, col) = max(0, min(1, occupancy));
                end
            else
                % 多个位置
                for i = 1:size(worldPos, 1)
                    obj.setOccupancy(worldPos(i, :), occupancy);
                end
            end
            
            obj.timestamp = datetime('now');
            obj.metadata.lastUpdateTime = datetime('now');
            obj.metadata.updateCount = obj.metadata.updateCount + 1;
        end
        
        function setUncertainty(obj, worldPos, uncertainty)
            %SETUNCERTAINTY 设置位置的不确定性
            % 输入:
            %   worldPos - 世界坐标 [x, y] 或 [x, y; x, y; ...]
            %   uncertainty - 不确定性 (0-1)
            
            if size(worldPos, 1) == 1
                % 单个位置
                if obj.isValidPosition(worldPos)
                    [row, col] = obj.worldToGrid(worldPos);
                    obj.uncertaintyGrid(row, col) = max(0, min(1, uncertainty));
                end
            else
                % 多个位置
                for i = 1:size(worldPos, 1)
                    obj.setUncertainty(worldPos(i, :), uncertainty);
                end
            end
            
            obj.timestamp = datetime('now');
        end
        
        function addStaticObstacle(obj, obstacle)
            %ADDSTATICOBSTACLE 添加静态障碍物
            % 输入:
            %   obstacle - 障碍物结构体
            %     .type - 类型 ('rectangle', 'circle', 'polygon')
            %     .position - 位置 [x, y]
            %     .parameters - 参数 (尺寸等)
            
            obstacle.id = length(obj.staticObstacles) + 1;
            obstacle.timestamp = datetime('now');
            obj.staticObstacles{end+1} = obstacle;
            
            % 更新占用栅格
            obj.updateObstacleGrid(obstacle, 1.0);
        end
        
        function addDynamicObject(obj, dynObject)
            %ADDDYNAMICOBJECT 添加动态对象
            % 输入:
            %   dynObject - 动态对象结构体
            %     .type - 类型 ('robot', 'human', 'unknown')
            %     .position - 位置 [x, y]
            %     .velocity - 速度 [vx, vy]
            %     .size - 尺寸 [width, height]
            %     .confidence - 置信度 (0-1)
            
            dynObject.id = length(obj.dynamicObjects) + 1;
            dynObject.timestamp = datetime('now');
            obj.dynamicObjects{end+1} = dynObject;
            
            % 更新占用栅格和不确定性
            occupancy = dynObject.confidence;
            uncertainty = 1 - dynObject.confidence;
            obj.updateDynamicObjectGrid(dynObject, occupancy, uncertainty);
        end
        
        function updateDynamicObject(obj, objectId, newState)
            %UPDATEDYNAMICOBJECT 更新动态对象状态
            % 输入:
            %   objectId - 对象ID
            %   newState - 新状态结构体
            
            if objectId > 0 && objectId <= length(obj.dynamicObjects)
                % 清除旧状态的栅格影响
                oldObject = obj.dynamicObjects{objectId};
                obj.updateDynamicObjectGrid(oldObject, 0, 0);
                
                % 更新对象状态
                newState.id = objectId;
                newState.timestamp = datetime('now');
                obj.dynamicObjects{objectId} = newState;
                
                % 应用新状态的栅格影响
                occupancy = newState.confidence;
                uncertainty = 1 - newState.confidence;
                obj.updateDynamicObjectGrid(newState, occupancy, uncertainty);
            end
        end
        
        function removeDynamicObject(obj, objectId)
            %REMOVEDYNAMICOBJECT 移除动态对象
            % 输入:
            %   objectId - 对象ID
            
            if objectId > 0 && objectId <= length(obj.dynamicObjects)
                % 清除栅格影响
                oldObject = obj.dynamicObjects{objectId};
                obj.updateDynamicObjectGrid(oldObject, 0, 0);
                
                % 移除对象
                obj.dynamicObjects(objectId) = [];
                
                % 重新分配ID
                for i = objectId:length(obj.dynamicObjects)
                    obj.dynamicObjects{i}.id = i;
                end
            end
        end
        
        function updateObstacleGrid(obj, obstacle, occupancy)
            %UPDATEOBSTACLEGRID 更新障碍物栅格
            % 输入:
            %   obstacle - 障碍物结构体
            %   occupancy - 占用概率
            
            switch obstacle.type
                case 'rectangle'
                    obj.updateRectangleGrid(obstacle.position, ...
                        obstacle.parameters.width, obstacle.parameters.height, occupancy);
                    
                case 'circle'
                    obj.updateCircleGrid(obstacle.position, ...
                        obstacle.parameters.radius, occupancy);
                    
                case 'polygon'
                    obj.updatePolygonGrid(obstacle.parameters.vertices, occupancy);
                    
                otherwise
                    warning('Unknown obstacle type: %s', obstacle.type);
            end
        end
        
        function updateRectangleGrid(obj, center, width, height, occupancy)
            %UPDATERECTANGLEGRID 更新矩形区域栅格
            % 输入:
            %   center - 中心位置 [x, y]
            %   width, height - 宽度和高度
            %   occupancy - 占用概率
            
            % 计算矩形边界
            xMin = center(1) - width/2 - obj.safetyMargin;
            xMax = center(1) + width/2 + obj.safetyMargin;
            yMin = center(2) - height/2 - obj.safetyMargin;
            yMax = center(2) + height/2 + obj.safetyMargin;
            
            % 转换为栅格坐标
            [rowMin, colMin] = obj.worldToGrid([xMin, yMax]);
            [rowMax, colMax] = obj.worldToGrid([xMax, yMin]);
            
            % 更新栅格
            for row = rowMin:rowMax
                for col = colMin:colMax
                    if row >= 1 && row <= size(obj.occupancyGrid, 1) && ...
                       col >= 1 && col <= size(obj.occupancyGrid, 2)
                        obj.occupancyGrid(row, col) = max(obj.occupancyGrid(row, col), occupancy);
                    end
                end
            end
        end
        
        function updateCircleGrid(obj, center, radius, occupancy)
            %UPDATECIRCLEGRID 更新圆形区域栅格
            % 输入:
            %   center - 中心位置 [x, y]
            %   radius - 半径
            %   occupancy - 占用概率
            
            expandedRadius = radius + obj.safetyMargin;
            
            % 计算影响范围
            [centerRow, centerCol] = obj.worldToGrid(center);
            gridRadius = ceil(expandedRadius / obj.resolution);
            
            % 更新栅格
            for row = max(1, centerRow - gridRadius):min(size(obj.occupancyGrid, 1), centerRow + gridRadius)
                for col = max(1, centerCol - gridRadius):min(size(obj.occupancyGrid, 2), centerCol + gridRadius)
                    worldPos = obj.gridToWorld(row, col);
                    distance = norm(worldPos - center);
                    
                    if distance <= expandedRadius
                        obj.occupancyGrid(row, col) = max(obj.occupancyGrid(row, col), occupancy);
                    end
                end
            end
        end
        
        function updatePolygonGrid(obj, vertices, occupancy)
            %UPDATEPOLYGONGRID 更新多边形区域栅格
            % 输入:
            %   vertices - 顶点列表 [x1, y1; x2, y2; ...]
            %   occupancy - 占用概率
            
            % 计算边界框
            xMin = min(vertices(:, 1)) - obj.safetyMargin;
            xMax = max(vertices(:, 1)) + obj.safetyMargin;
            yMin = min(vertices(:, 2)) - obj.safetyMargin;
            yMax = max(vertices(:, 2)) + obj.safetyMargin;
            
            % 转换为栅格坐标
            [rowMin, colMin] = obj.worldToGrid([xMin, yMax]);
            [rowMax, colMax] = obj.worldToGrid([xMax, yMin]);
            
            % 更新栅格
            for row = rowMin:rowMax
                for col = colMin:colMax
                    if row >= 1 && row <= size(obj.occupancyGrid, 1) && ...
                       col >= 1 && col <= size(obj.occupancyGrid, 2)
                        worldPos = obj.gridToWorld(row, col);
                        
                        % 检查点是否在多边形内
                        if obj.isPointInPolygon(worldPos, vertices)
                            obj.occupancyGrid(row, col) = max(obj.occupancyGrid(row, col), occupancy);
                        end
                    end
                end
            end
        end
        
        function updateDynamicObjectGrid(obj, dynObject, occupancy, uncertainty)
            %UPDATEDYNAMICOBJECTGRID 更新动态对象栅格
            % 输入:
            %   dynObject - 动态对象
            %   occupancy - 占用概率
            %   uncertainty - 不确定性
            
            % 预测未来位置 (考虑速度)
            if isfield(dynObject, 'velocity')
                predictTime = 1.0; % 预测1秒后位置
                futurePos = dynObject.position + dynObject.velocity * predictTime;
            else
                futurePos = dynObject.position;
            end
            
            % 更新当前位置
            obj.updateCircleGrid(dynObject.position, max(dynObject.size)/2, occupancy);
            obj.updateCircleGrid(dynObject.position, max(dynObject.size)/2, uncertainty);
            
            % 更新预测位置 (降低置信度)
            if norm(dynObject.velocity) > 0.1 % 如果在运动
                obj.updateCircleGrid(futurePos, max(dynObject.size)/2, occupancy * 0.5);
                obj.updateCircleGrid(futurePos, max(dynObject.size)/2, uncertainty * 1.5);
            end
        end
        
        function inside = isPointInPolygon(obj, point, vertices)
            %ISPOINTINPOLYGON 检查点是否在多边形内
            % 输入:
            %   point - 测试点 [x, y]
            %   vertices - 多边形顶点 [x1, y1; x2, y2; ...]
            % 输出:
            %   inside - 是否在内部
            
            x = point(1);
            y = point(2);
            n = size(vertices, 1);
            inside = false;
            
            j = n;
            for i = 1:n
                xi = vertices(i, 1);
                yi = vertices(i, 2);
                xj = vertices(j, 1);
                yj = vertices(j, 2);
                
                if ((yi > y) ~= (yj > y)) && (x < (xj - xi) * (y - yi) / (yj - yi) + xi)
                    inside = ~inside;
                end
                j = i;
            end
        end
        
        function isFree = isFree(obj, worldPos, threshold)
            %ISFREE 检查位置是否自由
            % 输入:
            %   worldPos - 世界坐标 [x, y]
            %   threshold - 占用阈值 (可选, 默认0.5)
            % 输出:
            %   isFree - 是否自由
            
            if nargin < 3
                threshold = 0.5;
            end
            
            occupancy = obj.getOccupancy(worldPos);
            isFree = occupancy < threshold;
        end
        
        function isOccupied = isOccupied(obj, worldPos, threshold)
            %ISOCCUPIED 检查位置是否被占用
            % 输入:
            %   worldPos - 世界坐标 [x, y]
            %   threshold - 占用阈值 (可选, 默认0.5)
            % 输出:
            %   isOccupied - 是否被占用
            
            if nargin < 3
                threshold = 0.5;
            end
            
            occupancy = obj.getOccupancy(worldPos);
            isOccupied = occupancy >= threshold;
        end
        
        function isUncertain = isUncertain(obj, worldPos, threshold)
            %ISUNCERTAIN 检查位置是否不确定
            % 输入:
            %   worldPos - 世界坐标 [x, y]
            %   threshold - 不确定性阈值 (可选, 默认0.3)
            % 输出:
            %   isUncertain - 是否不确定
            
            if nargin < 3
                threshold = 0.3;
            end
            
            uncertainty = obj.getUncertainty(worldPos);
            isUncertain = uncertainty >= threshold;
        end
        
        function clearMap(obj)
            %CLEARMAP 清空地图
            obj.occupancyGrid(:) = 0;
            obj.uncertaintyGrid(:) = 0;
            obj.dynamicObjects = {};
            obj.staticObstacles = {};
            obj.timestamp = datetime('now');
        end
        
        function inflateObstacles(obj, inflationRadius)
            %INFLATEOBSTACLES 膨胀障碍物
            % 输入:
            %   inflationRadius - 膨胀半径 (米)
            
            if inflationRadius <= 0
                return;
            end
            
            % 创建膨胀核
            kernelSize = ceil(inflationRadius / obj.resolution);
            [X, Y] = meshgrid(-kernelSize:kernelSize, -kernelSize:kernelSize);
            kernel = (X.^2 + Y.^2) <= (kernelSize^2);
            
            % 应用膨胀
            obj.occupancyGrid = imdilate(obj.occupancyGrid, kernel);
            obj.timestamp = datetime('now');
        end
        
        function smoothMap(obj, smoothingKernel)
            %SMOOTHMAP 平滑地图
            % 输入:
            %   smoothingKernel - 平滑核 (可选)
            
            if nargin < 2
                smoothingKernel = fspecial('gaussian', [5, 5], 1);
            end
            
            obj.occupancyGrid = imfilter(obj.occupancyGrid, smoothingKernel, 'same');
            obj.uncertaintyGrid = imfilter(obj.uncertaintyGrid, smoothingKernel, 'same');
            obj.timestamp = datetime('now');
        end
        
        % 依赖属性的get方法
        function gridSize = get.gridSize(obj)
            %GET.GRIDSIZE 获取栅格尺寸
            gridSize = size(obj.occupancyGrid);
        end
        
        function totalCells = get.totalCells(obj)
            %GET.TOTALCELLS 获取总栅格数
            totalCells = numel(obj.occupancyGrid);
        end
        
        function occupiedCells = get.occupiedCells(obj)
            %GET.OCCUPIEDCELLS 获取占用栅格数
            occupiedCells = sum(obj.occupancyGrid(:) > 0.5);
        end
        
        function freeCells = get.freeCells(obj)
            %GET.FREECELLS 获取自由栅格数
            freeCells = sum(obj.occupancyGrid(:) < 0.5);
        end
        
        function uncertainCells = get.uncertainCells(obj)
            %GET.UNCERTAINCELLS 获取不确定栅格数
            uncertainCells = sum(obj.uncertaintyGrid(:) > 0.3);
        end
        
        function mapStruct = toStruct(obj)
            %TOSTRUCT 转换为结构体
            mapStruct = struct();
            props = properties(obj);
            
            for i = 1:length(props)
                mapStruct.(props{i}) = obj.(props{i});
            end
        end
        
        function fromStruct(obj, mapStruct)
            %FROMSTRUCT 从结构体恢复
            fields = fieldnames(mapStruct);
            
            for i = 1:length(fields)
                if isprop(obj, fields{i})
                    obj.(fields{i}) = mapStruct.(fields{i});
                end
            end
        end
        
        function visualize(obj, figureHandle)
            %VISUALIZE 可视化地图
            % 输入:
            %   figureHandle - 图形句柄 (可选)
            
            if nargin < 2
                figureHandle = figure;
            else
                figure(figureHandle);
            end
            
            % 创建子图
            subplot(2, 2, 1);
            imagesc(obj.occupancyGrid);
            colorbar;
            title('Occupancy Grid');
            axis equal tight;
            
            subplot(2, 2, 2);
            imagesc(obj.uncertaintyGrid);
            colorbar;
            title('Uncertainty Grid');
            axis equal tight;
            
            subplot(2, 2, 3);
            combinedMap = obj.occupancyGrid + 0.5 * obj.uncertaintyGrid;
            imagesc(combinedMap);
            colorbar;
            title('Combined Map');
            axis equal tight;
            
            subplot(2, 2, 4);
            % 显示动态对象
            imagesc(obj.occupancyGrid);
            hold on;
            for i = 1:length(obj.dynamicObjects)
                dynObj = obj.dynamicObjects{i};
                [row, col] = obj.worldToGrid(dynObj.position);
                plot(col, row, 'ro', 'MarkerSize', 10, 'LineWidth', 2);
                
                % 显示速度向量
                if isfield(dynObj, 'velocity') && norm(dynObj.velocity) > 0.1
                    velScale = 20; % 速度显示比例
                    quiver(col, row, dynObj.velocity(1)*velScale, -dynObj.velocity(2)*velScale, ...
                           'r', 'LineWidth', 2, 'MaxHeadSize', 0.5);
                end
            end
            hold off;
            title('Dynamic Objects');
            axis equal tight;
            
            sgtitle(sprintf('Environment Map (%.1f×%.1f m, %.2f m/pixel)', ...
                obj.mapSize(1), obj.mapSize(2), obj.resolution));
        end
        
        function str = toString(obj)
            %TOSTRING 转换为字符串描述
            str = sprintf(['EnvironmentMap: Size=[%.1f×%.1f]m, Resolution=%.3fm/pixel, ' ...
                          'Grid=[%d×%d], Occupied=%d/%d (%.1f%%), Uncertain=%d (%.1f%%)'], ...
                         obj.mapSize(1), obj.mapSize(2), obj.resolution, ...
                         obj.gridSize(1), obj.gridSize(2), ...
                         obj.occupiedCells, obj.totalCells, ...
                         obj.occupiedCells/obj.totalCells*100, ...
                         obj.uncertainCells, obj.uncertainCells/obj.totalCells*100);
        end
        
        function addBoundaryObstacles(obj)
            %ADDBOUNDARYOBSTACLES 添加边界障碍物
            % 在地图四周添加边界障碍物
            
            % 添加四个边界
            % 上边界
            obstacle = struct();
            obstacle.type = 'rectangle';
            obstacle.position = [obj.mapSize(1)/2, obj.mapSize(2)-0.05];
            obstacle.parameters = struct('width', obj.mapSize(1), 'height', 0.1);
            obj.addStaticObstacle(obstacle);
            
            % 下边界  
            obstacle = struct();
            obstacle.type = 'rectangle';
            obstacle.position = [obj.mapSize(1)/2, 0.05];
            obstacle.parameters = struct('width', obj.mapSize(1), 'height', 0.1);
            obj.addStaticObstacle(obstacle);
            
            % 左边界
            obstacle = struct();
            obstacle.type = 'rectangle';
            obstacle.position = [0.05, obj.mapSize(2)/2];
            obstacle.parameters = struct('width', 0.1, 'height', obj.mapSize(2));
            obj.addStaticObstacle(obstacle);
            
            % 右边界
            obstacle = struct();
            obstacle.type = 'rectangle';
            obstacle.position = [obj.mapSize(1)-0.05, obj.mapSize(2)/2];
            obstacle.parameters = struct('width', 0.1, 'height', obj.mapSize(2));
            obj.addStaticObstacle(obstacle);
        end
        
        function addObstacle(obj, bottomLeft, topRight)
            %ADDOBSTACLE 添加矩形障碍物
            % 输入:
            %   bottomLeft - 左下角坐标 [x, y]
            %   topRight - 右上角坐标 [x, y]
            
            % 验证输入参数
            if ~(isnumeric(bottomLeft) && length(bottomLeft) == 2)
                error('bottomLeft must be a numeric array of length 2');
            end
            if ~(isnumeric(topRight) && length(topRight) == 2)
                error('topRight must be a numeric array of length 2');
            end
            
            % 确保bottomLeft确实在左下，topRight在右上
            minX = min(bottomLeft(1), topRight(1));
            maxX = max(bottomLeft(1), topRight(1));
            minY = min(bottomLeft(2), topRight(2));
            maxY = max(bottomLeft(2), topRight(2));
            
            % 创建障碍物结构体并调用addStaticObstacle方法
            obstacle = struct();
            obstacle.type = 'rectangle';
            obstacle.position = [(minX + maxX)/2, (minY + maxY)/2];
            obstacle.parameters = struct('width', maxX - minX, 'height', maxY - minY);
            obj.addStaticObstacle(obstacle);
        end
        
        function disp(obj)
            %DISP 显示地图信息
            fprintf('%s\n', obj.toString());
            fprintf('Static Obstacles: %d\n', length(obj.staticObstacles));
            fprintf('Dynamic Objects: %d\n', length(obj.dynamicObjects));
            fprintf('Last Update: %s\n', char(obj.timestamp));
        end
    end
end