-- Run as a separate action so the first review remains reproducible.
local directory=debug.getinfo(1,"S").source:sub(2):gsub("\\","/"):match("^(.*)/")
assert(loadfile(directory.."/reaper_ensemble.lua"))("balanced")
