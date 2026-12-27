-- An example community extension: one assertion and one scenario step.
return {
	name = "Horror Kit (example)",
	version = "1.0.0",
	playcheckApi = 1,
	author = "3M Direct Labs",
	description = "Checks lighting levels for dark scenes.",
	setup = function(pc)
		local Lighting = game:GetService("Lighting")
		pc.assertion("darkerThan", {
			arity = 1,
			help = "(brightness) Lighting.Brightness is below the value",
			run = function(_, limit)
				return {
					pass = Lighting.Brightness < limit,
					expected = `below {limit}`,
					actual = tostring(Lighting.Brightness),
					subject = "Lighting.Brightness",
				}
			end,
		})
		pc.action("setTimeOfDay", {
			label = "Set the time of day",
			help = "Changes Lighting.ClockTime for this session only.",
			params = { { name = "hour", type = "number", required = true, help = "0 to 24" } },
			run = function(t, step) t:setProperty("Lighting", "ClockTime", step.hour) end,
		})
	end,
}
