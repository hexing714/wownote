local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local Codec = {}

local SHARE_PREFIX = "!WN1!"
local SHARE_SUFFIX = "!"
local CIPHER_KEY = "WowNote#Forever#16001#ShareKey"
local B64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

-- Build Base64 decode lookup once
local B64_DEC = {}
for i = 1, #B64_CHARS do
    B64_DEC[B64_CHARS:byte(i)] = i - 1
end

-- Pure Lua 5.1 byte XOR (no bit/bit32 dependency)
local function bxorByte(a, b)
    local res = 0
    local bitVal = 1
    for _ = 1, 8 do
        local ra = a % 2
        local rb = b % 2
        if ra ~= rb then
            res = res + bitVal
        end
        a = (a - ra) / 2
        b = (b - rb) / 2
        bitVal = bitVal * 2
    end
    return res
end

-- Adler-32 checksum (returns 4 bytes big-endian)
local function adler32Bytes(str)
    local s1 = 1
    local s2 = 0
    local MOD = 65521
    for i = 1, #str do
        s1 = (s1 + str:byte(i)) % MOD
        s2 = (s2 + s1) % MOD
    end
    local b1 = math.floor(s2 / 256) % 256
    local b2 = s2 % 256
    local b3 = math.floor(s1 / 256) % 256
    local b4 = s1 % 256
    return string.char(b1, b2, b3, b4)
end

-- RC4-drop256 stream cipher (symmetric encrypt/decrypt)
local function rc4Transform(keyStr, dataStr)
    local S = {}
    for i = 0, 255 do
        S[i] = i
    end
    local keyLen = #keyStr
    local j = 0
    for i = 0, 255 do
        j = (j + S[i] + keyStr:byte((i % keyLen) + 1)) % 256
        S[i], S[j] = S[j], S[i]
    end

    -- Drop first 256 keystream bytes
    local i = 0
    j = 0
    for _ = 1, 256 do
        i = (i + 1) % 256
        j = (j + S[i]) % 256
        S[i], S[j] = S[j], S[i]
    end

    local out = {}
    for k = 1, #dataStr do
        i = (i + 1) % 256
        j = (j + S[i]) % 256
        S[i], S[j] = S[j], S[i]
        local ks = S[(S[i] + S[j]) % 256]
        out[k] = string.char(bxorByte(dataStr:byte(k), ks))
    end
    return table.concat(out)
end

-- Encode raw binary data into a Base64 ASCII string.
function Codec.Base64Encode(data)
    local out = {}
    local len = #data
    local idx = 1
    local outIdx = 1
    while idx <= len do
        local b1 = data:byte(idx) or 0
        local b2 = data:byte(idx + 1)
        local b3 = data:byte(idx + 2)

        local n1 = math.floor(b1 / 4)
        local n2 = (b1 % 4) * 16 + math.floor((b2 or 0) / 16)
        local n3 = ((b2 or 0) % 16) * 4 + math.floor((b3 or 0) / 64)
        local n4 = (b3 or 0) % 64

        out[outIdx] = B64_CHARS:sub(n1 + 1, n1 + 1)
        out[outIdx + 1] = B64_CHARS:sub(n2 + 1, n2 + 1)
        out[outIdx + 2] = b2 and B64_CHARS:sub(n3 + 1, n3 + 1) or "="
        out[outIdx + 3] = b3 and B64_CHARS:sub(n4 + 1, n4 + 1) or "="
        outIdx = outIdx + 4
        idx = idx + 3
    end
    return table.concat(out)
end

-- Decode a Base64 ASCII string back into raw binary bytes.
function Codec.Base64Decode(b64)
    local clean = b64:gsub("%s+", "")
    if #clean == 0 or (#clean % 4) ~= 0 then
        return nil, "invalid_base64_length"
    end
    local out = {}
    local outIdx = 1
    local len = #clean
    for i = 1, len, 4 do
        local c1 = clean:byte(i)
        local c2 = clean:byte(i + 1)
        local c3 = clean:byte(i + 2)
        local c4 = clean:byte(i + 3)

        local v1 = B64_DEC[c1]
        local v2 = B64_DEC[c2]
        local pad3 = (c3 == 61) -- '='
        local pad4 = (c4 == 61)
        local v3 = pad3 and 0 or B64_DEC[c3]
        local v4 = pad4 and 0 or B64_DEC[c4]

        if not v1 or not v2 or not v3 or not v4 then
            return nil, "invalid_base64_char"
        end

        local b1 = v1 * 4 + math.floor(v2 / 16)
        out[outIdx] = string.char(b1)
        outIdx = outIdx + 1

        if not pad3 then
            local b2 = (v2 % 16) * 16 + math.floor(v3 / 4)
            out[outIdx] = string.char(b2)
            outIdx = outIdx + 1
        end
        if not pad4 then
            local b3 = (v3 % 4) * 64 + v4
            out[outIdx] = string.char(b3)
            outIdx = outIdx + 1
        end
    end
    return table.concat(out), nil
end

local _saltCounter = 0
-- Generate a 4-byte pseudo-random salt for per-message RC4 key diversification.
local function generateSalt4()
    _saltCounter = (_saltCounter + 1) % 65536
    local t = ns.GetTimestamp and ns.GetTimestamp() or os.time()
    local c = (_G and _G.GetTime and math.floor(_G.GetTime() * 1000)) or (os.clock and math.floor(os.clock() * 1000)) or 0
    local s1 = (t + _saltCounter) % 256
    local s2 = (math.floor(t / 256) + c) % 256
    local s3 = (math.floor(c / 256) + _saltCounter * 7) % 256
    local s4 = (s1 + s2 + s3 + 173) % 256
    return string.char(s1, s2, s3, s4)
end

--------------------------------------------------------------------------------
-- Public Share Encrypt / Decrypt API
--------------------------------------------------------------------------------
-- Encrypt plaintext with salted RC4-drop256 and Adler-32 checksum into a chat-safe !WN1!...! string.
function Codec.Encrypt(plaintext)
    if type(plaintext) ~= "string" then
        plaintext = tostring(plaintext or "")
    end
    local salt = generateSalt4()
    local checksum = adler32Bytes(plaintext)
    local cipher = rc4Transform(CIPHER_KEY .. salt, plaintext)
    local payload = salt .. checksum .. cipher
    local encoded = SHARE_PREFIX .. Codec.Base64Encode(payload) .. SHARE_SUFFIX
    if ns.Logger then
        ns.Logger:Debug("Codec", string.format("Encrypted %d bytes -> %d chars", #plaintext, #encoded))
    end
    return encoded
end

-- Validate, Base64-decode, decrypt, and verify checksum of a !WN1!...! share string.
function Codec.Decrypt(encoded)
    if type(encoded) ~= "string" then
        return nil, "empty"
    end
    local clean = encoded:gsub("%s+", "")
    if clean == "" then
        return nil, "empty"
    end
    if clean:sub(1, #SHARE_PREFIX) ~= SHARE_PREFIX or clean:sub(-#SHARE_SUFFIX) ~= SHARE_SUFFIX then
        return nil, "invalid_format"
    end

    local b64 = clean:sub(#SHARE_PREFIX + 1, #clean - #SHARE_SUFFIX)
    local raw, decErr = Codec.Base64Decode(b64)
    if not raw then
        return nil, decErr or "decode_failed"
    end
    if #raw < 8 then
        return nil, "truncated"
    end

    local salt = raw:sub(1, 4)
    local expectedChecksum = raw:sub(5, 8)
    local cipher = raw:sub(9)

    local plaintext = rc4Transform(CIPHER_KEY .. salt, cipher)
    local actualChecksum = adler32Bytes(plaintext)
    if actualChecksum ~= expectedChecksum then
        return nil, "checksum_mismatch"
    end

    if ns.Logger then
        ns.Logger:Debug("Codec", string.format("Decrypted %d chars -> %d bytes", #encoded, #plaintext))
    end
    return plaintext, nil
end

--------------------------------------------------------------------------------
-- TXT Formatting & Export (Current Page or All Pages -> note.txt)
--------------------------------------------------------------------------------
-- Strip WoW color codes and convert hyperlinks to readable plain text.
function Codec.StripWowEscapes(str)
    if type(str) ~= "string" then
        return ""
    end
    -- Replace WoW hyperlinks with readable display text [Name]
    local s = str:gsub("|c%x%x%x%x%x%x%x%x|H[^|]+|h(.-)|h|r", "%1")
    s = s:gsub("|H[^|]+|h(.-)|h", "%1")
    s = s:gsub("|c%x%x%x%x%x%x%x%x", "")
    s = s:gsub("|r", "")
    return s
end

-- Serialize a page's body or checklist items into plain text lines.
function Codec.GetPagePlainContent(page)
    if not page then
        return ""
    end
    if page.mode == "checklist" then
        local lines = {}
        local items = page.items or {}
        for i = 1, #items do
            local it = items[i]
            local prefix = it.checked and "[x] " or "[ ] "
            lines[i] = prefix .. tostring(it.text or "")
        end
        return table.concat(lines, "\n")
    end
    return tostring(page.text or "")
end

-- Format a single page with header metadata for TXT export.
function Codec.FormatPageAsTxt(page, stripEscapes)
    if not page then
        return ""
    end
    local content = Codec.GetPagePlainContent(page)
    if stripEscapes ~= false then
        content = Codec.StripWowEscapes(content)
    end
    local modeLabel = (page.mode == "checklist") and "Checklist" or "Text"
    local updated = ns.FormatDateTime and ns.FormatDateTime(page.updatedAt) or ""
    local lines = {
        string.format("# %s (%s | %s)", tostring(page.title or "Untitled"), modeLabel, updated),
        "----------------------------------------",
        content,
    }
    return table.concat(lines, "\n")
end

-- Format multiple pages separated by dividers for full-notebook TXT export.
function Codec.FormatAllPagesAsTxt(pages, stripEscapes)
    local blocks = {}
    for i = 1, #(pages or {}) do
        blocks[i] = Codec.FormatPageAsTxt(pages[i], stripEscapes)
    end
    return table.concat(blocks, "\n\n========================================\n\n")
end

-- Export the current page or all pages to TXT, saving to SavedVariables cache (or disk offline).
function Codec.ExportTxt(scope, filename)
    scope = (scope == "all") and "all" or "page"
    filename = ns.Trim(filename or "")
    if filename == "" then
        filename = "note.txt"
    end

    local txt = ""
    if scope == "all" then
        local pages = ns.NoteManager and ns.NoteManager:GetAllPagesOrdered() or {}
        txt = Codec.FormatAllPagesAsTxt(pages, true)
    else
        local page = ns.NoteManager and ns.NoteManager:GetActivePage()
        txt = Codec.FormatPageAsTxt(page, true)
    end

    -- Persist into SavedVariables so companion script export_note.bat can write addon/note.txt
    if ns.Storage and ns.Storage.db then
        ns.Storage.db.exportedTxt = txt
        ns.Storage.db.exportedFilename = filename
        ns.Storage.db.exportedScope = scope
        ns.Storage.db.exportedAt = ns.GetTimestamp and ns.GetTimestamp() or os.time()
    end

    -- Direct file write only if host runtime exposes io.open (offline Lua / dev environment)
    if _G and type(_G.io) == "table" and type(_G.io.open) == "function" then
        local f, err = _G.io.open(filename, "wb")
        if f then
            f:write(txt)
            f:close()
            return txt, "file_written", filename
        end
        return txt, "write_error", err
    end

    return txt, "saved_vars", filename
end

ns.Codec = Codec
return Codec
