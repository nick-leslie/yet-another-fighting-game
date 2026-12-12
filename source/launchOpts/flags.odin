package launchOpts


// this package is flags for launching the exe

modes :: enum {
	game,
	editor,
}

LaunchOptions :: struct {
	window:[dynamic]string,
}

WindowOptions :: struct {
	mode:modes,
	player:int `player number`,
	//todo set log level here
	profile:bool`should profile`,
}

parse_window_string :: proc(window_string:WindowOptions) {

}
