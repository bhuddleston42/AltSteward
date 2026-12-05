strmatch=string.match
securecallfunction=function(fn,...)return fn(...)end
assert(loadfile('Libs/LibStub.lua'))();assert(loadfile('Libs/CallbackHandler-1.0.lua'))();assert(loadfile('Libs/LibDataBroker-1.1.lua'))()
local ldb=LibStub('LibDataBroker-1.1');local object=ldb:NewDataObject('Embedded library check',{type='launcher',text='Ready'});assert(object and object.text=='Ready');object.text='Updated';assert(object.text=='Updated');print('Embedded broker libraries load independently')
