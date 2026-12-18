local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local RingBuffer = {}
RingBuffer.__index = RingBuffer

-- Create a new fixed-capacity ring buffer instance.
function RingBuffer.New(capacity)
    local cap = tonumber(capacity) or 100
    if cap < 1 then
        cap = 1
    end
    local self = setmetatable({
        _cap = math.floor(cap),
        _data = {},
        _head = 1,   -- index of oldest item when full
        _count = 0,
    }, RingBuffer)
    return self
end

-- Return the maximum capacity of the ring buffer.
function RingBuffer:Capacity()
    return self._cap
end

-- Return the current number of stored elements.
function RingBuffer:Count()
    return self._count
end

-- Append an item to the buffer, overwriting the oldest entry when full.
function RingBuffer:Push(item)
    if self._count < self._cap then
        self._count = self._count + 1
        local idx = ((self._head + self._count - 2) % self._cap) + 1
        self._data[idx] = item
    else
        self._data[self._head] = item
        self._head = (self._head % self._cap) + 1
    end
end

-- Retrieve an item by 1-based chronological index (1 = oldest, Count() = newest).
function RingBuffer:Get(index)
    if index < 1 or index > self._count then
        return nil
    end
    local idx = ((self._head + index - 2) % self._cap) + 1
    return self._data[idx]
end

-- Retrieve an item by 1-based reverse index (1 = newest, Count() = oldest).
function RingBuffer:GetNewest(index)
    if index < 1 or index > self._count then
        return nil
    end
    return self:Get(self._count - index + 1)
end

-- Export all stored items into a new array ordered from oldest to newest.
function RingBuffer:ToArray()
    local out = {}
    for i = 1, self._count do
        out[i] = self:Get(i)
    end
    return out
end

-- Export all stored items into a new array ordered from newest to oldest.
function RingBuffer:ToArrayNewestFirst()
    local out = {}
    for i = 1, self._count do
        out[i] = self:GetNewest(i)
    end
    return out
end

-- Find the newest item matching the given predicate function.
function RingBuffer:Find(predicate)
    if type(predicate) ~= "function" then
        return nil
    end
    for i = 1, self._count do
        local item = self:GetNewest(i)
        if predicate(item) then
            return item
        end
    end
    return nil
end

-- Remove all items and reset the ring buffer indices.
function RingBuffer:Clear()
    self._data = {}
    self._head = 1
    self._count = 0
end

ns.RingBuffer = RingBuffer
return RingBuffer
