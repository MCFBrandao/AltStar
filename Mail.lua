-- Remembers when each character's mail expires. The game only shows the mailbox while you stand at one.
local _, ns = ...

local Safe = ns.Safe
local SOON = 3 * 86400
local open = false

local function Scan()
    local key = ns.CurrentKey()
    local char = key and ns.db.characters[key]
    if not open or not char then return end
    local now, expiries = GetServerTime(), {}
    for index = 1, (GetInboxNumItems()) do
        local _, _, _, _, money, cod, daysLeft, itemCount = GetInboxHeaderInfo(index)
        money, cod, daysLeft, itemCount = Safe(money), Safe(cod), Safe(daysLeft), Safe(itemCount)
        -- Plain letters and cash on delivery hold nothing of yours to lose.
        if daysLeft and (cod or 0) == 0 and ((money or 0) > 0 or (itemCount or 0) > 0) then
            table.insert(expiries, math.floor(now + daysLeft * 86400))
        end
    end
    table.sort(expiries)
    char.mail = #expiries > 0 and expiries or nil
    ns.RefreshAlts()
end

ns.On("MAIL_SHOW", function() open = true end)
ns.On("MAIL_CLOSED", function() open = false end)
ns.On("MAIL_INBOX_UPDATE", Scan)

-- Seconds until the next mail expires, and whether that is soon. Nil without mail.
function ns.NextMail(char)
    local now = GetServerTime()
    for _, expires in ipairs(char.mail or {}) do
        if expires > now then
            return expires - now, expires - now <= SOON
        end
    end
end
