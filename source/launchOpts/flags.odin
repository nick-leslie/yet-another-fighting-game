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
	ip_string:string,
	bind_port:int,
	target_port:int,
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
		if strings.has_prefix(str,"ip") {
			sections := strings.split(str,":",context.temp_allocator)
			assert(len(sections) > 3,"should have 3 sections")
			addr := sections[1] // todo check this
			opts.ip_string = addr
			bind_port := sections[2]
			bind_port_num, bind_ok := strconv.parse_int(bind_port)
			assert(bind_ok,"bind port needs to be a number")
			opts.target_port = bind_port_num
			if len(sections) == 4 {
				target_port := sections[3]
				log.debug(target_port)
				target_port_num, target_ok := strconv.parse_int(target_port)
				assert(target_ok,"target port needs to be a number")
				opts.target_port = target_port_num
			} else {
				opts.target_port = bind_port_num
			}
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
	log.debug(opts)
	return opts
}
