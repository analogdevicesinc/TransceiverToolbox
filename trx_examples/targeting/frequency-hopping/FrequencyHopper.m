classdef FrequencyHopper < ...
        adi.common.Attribute & ...
        adi.common.DebugAttribute & ...
        adi.common.IIOBase
    % FrequencyHopper Frequency hopper controller (axi-hopper)
    %   Configures the frequency hopper core of the frequency-hopping
    %   targeting example through the device attributes of its driver
    %   (hopper.patch): dwell_samples, hopping_enable, forced_enable,
    %   manual_profile_enable and manual_profile_indx. setup writes all
    %   of them; after setup each property writes its attribute when set.
    %   The object moves no data: a step returns 0 and false.
    %
    %   h = FrequencyHopper('uri', 'ip:analog.local');
    %   h.DwellSamples = 20000;
    %   h.HoppingEnable = true;
    %   h();
    properties
        % DwellSamples Dwell Samples
        %   Samples spent on each profile, an integer from 1 to 2^31
        DwellSamples = 1024
        % ManualProfileIndex Manual Profile Index
        %   Fastlock profile used when ManualProfileEnable is true, an
        %   integer from 0 to 7
        ManualProfileIndex = 0
    end

    properties (Logical)
        % ManualProfileEnable Manual Profile Enable
        ManualProfileEnable = false
        % HoppingEnable Hopping Enable
        HoppingEnable = false
        % ForcedEnabled Forced Enabled
        ForcedEnabled = true
    end

    properties (Nontunable, Hidden)
        Timeout = Inf
        kernelBuffersCount = 0
        dataTypeStr = 'int16'
        phyDevName = 'axi-hopper'
        devName = 'axi-hopper'
        SamplesPerFrame = 0
    end

    properties (Hidden, Constant, Logical)
        ComplexData = false
    end

    properties (Nontunable, Hidden, Constant)
        Type = 'Rx'
        channel_names = {''}
    end

    properties (Hidden, Nontunable, Access = protected)
        isOutput = false
    end

    properties (Hidden, Access = protected)
        ConnectedToDevice = false
    end

    methods

        %% Constructor
        function obj = FrequencyHopper(varargin)
            coder.allowpcode('plain');
            obj = obj@adi.common.IIOBase(varargin{:});
        end

        % Check DwellSamples
        function set.DwellSamples(obj, value)
            % the driver takes at most 2^31
            validateattributes(value, {'double', 'single'}, ...
                               {'real', 'scalar', 'finite', 'nonnan', 'nonempty', 'integer', '>', 0, '<=', 2^31}, ...
                               '', 'DwellSamples');
            obj.DwellSamples = value;
            if obj.ConnectedToDevice
                obj.setDeviceAttributeRAW('dwell_samples', sprintf('%d', value));
            end
        end

        % Check ManualProfileIndex
        function set.ManualProfileIndex(obj, value)
            % the driver takes 0 to 7
            validateattributes(value, {'double', 'single'}, ...
                               {'real', 'scalar', 'finite', 'nonnan', 'nonempty', 'integer', '>=', 0, '<=', 7}, ...
                               '', 'ManualProfileIndex');
            obj.ManualProfileIndex = value;
            if obj.ConnectedToDevice
                obj.setDeviceAttributeRAW('manual_profile_indx', sprintf('%d', value));
            end
        end

        % Check ManualProfileEnable
        function set.ManualProfileEnable(obj, value)
            obj.ManualProfileEnable = value;
            if obj.ConnectedToDevice
                obj.setDeviceAttributeRAW('manual_profile_enable', sprintf('%d', value));
            end
        end

        % Check HoppingEnable
        function set.HoppingEnable(obj, value)
            obj.HoppingEnable = value;
            if obj.ConnectedToDevice
                obj.setDeviceAttributeRAW('hopping_enable', sprintf('%d', value));
            end
        end

        % Check ForcedEnabled
        function set.ForcedEnabled(obj, value)
            obj.ForcedEnabled = value;
            if obj.ConnectedToDevice
                obj.setDeviceAttributeRAW('forced_enable', sprintf('%d', value));
            end
        end

    end

    %% Called by adi.common.IIOBase (as in adi.common.RxTx)
    methods (Hidden, Access = {?handle})

        function status = configureChanBuffers(obj)
            % Called by the setup of adi.common.IIOBase once axi-hopper is
            % found: no channel and no buffer, only the attributes
            obj.ConnectedToDevice = true;
            setupInit(obj);
            status = 0;
        end

        function releaseChanBuffers(obj)
            % Called by the release of adi.common.IIOBase
            obj.ConnectedToDevice = false;
        end

    end

    %% API Functions
    methods (Hidden, Access = protected)

        function [data, valid] = stepImpl(~)
            data = 0;
            valid = false;
        end

        function setupInit(obj)
            % Do writes directly to hardware without using set methods.
            % This is required since Simulink support doesn't support
            % modification to nontunable variables at SetupImpl
            obj.setDeviceAttributeRAW('dwell_samples', sprintf('%d', obj.DwellSamples));
            obj.setDeviceAttributeRAW('manual_profile_indx', sprintf('%d', obj.ManualProfileIndex));
            obj.setDeviceAttributeRAW('manual_profile_enable', sprintf('%d', obj.ManualProfileEnable));
            obj.setDeviceAttributeRAW('hopping_enable', sprintf('%d', obj.HoppingEnable));
            obj.setDeviceAttributeRAW('forced_enable', sprintf('%d', obj.ForcedEnabled));
        end

    end
end
