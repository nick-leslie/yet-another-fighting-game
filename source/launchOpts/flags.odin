package launchOpts


// this package is flags for launching the exe

modes :: enum {
	game,
	editor,
}

LaunchOptions :: struct {
	windows:[dynamic]string `args:"name=window" usage:"used to spawn and configure windows"`,
}

WindowOptions :: struct {
	mode:modes,
	player:int `player number`,
	//todo set log level here
	profile:bool`should profile`,
}

parse_window_string :: proc(window_string:WindowOptions) {

}
