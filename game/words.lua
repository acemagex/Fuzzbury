-- The words of one language, from content/words/. What a translation lacks shows up in English.
--
--   words("adopted", { name = "Bo" })     words("mood", "happy")     words.list("letters")

return function(load, language)
  local english = load("content.words.en")
  local mine = language ~= "en" and load("content.words." .. language) or english
  local words = {}

  local function find(key, which)
    for _, from in ipairs({ mine, english }) do
      local text = from[key]
      if which and type(text) == "table" then text = text[which] end
      if type(text) == "string" then return text end
    end
    return which or key -- a word that is missing everywhere still says what it is
  end

  function words.list(key) return mine[key] or english[key] end

  return setmetatable(words, {
    __call = function(_, key, more)
      if type(more) ~= "table" then return find(key, more) end
      return (string.gsub(find(key), "{([a-z]+)}", function(name) return more[name] end))
    end,
  })
end
