function rosmsgOut = DebugFlag(slBusIn, rosmsgOut)
%#codegen
%   Copyright 2021 The MathWorks, Inc.
    rosmsgOut.name = char(slBusIn.name);
    rosmsgOut.value = double(slBusIn.value);
end
