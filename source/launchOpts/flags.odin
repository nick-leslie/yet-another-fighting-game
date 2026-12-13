package launchOpts


import "core:strings"
import "core:strconv"
@(require) import "core:log"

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

parse_window_string :: proc(window_string:string) -> WindowOptions{
	window_string := window_string
	//get the pNum out
	//optional profile is true or false
	//mode default is game
	opts:= WindowOptions{
		mode=.game,
		profile = false,
	}
	for str in strings.split_by_byte_iterator(&window_string, ',') {
		if strings.has_prefix(str,"p") {
			num_str := strings.split(str,"p",context.temp_allocator)[1]
			num, ok := strconv.parse_int(num_str)
			assert(ok,"this needs to be a number")
			opts.player = num
		}
		switch str {
		case "game":
			opts.mode = .game
		case "editor":
			opts.mode = .editor
		case "profile":
			opts.profile = true
		}
	}
	return opts
}
