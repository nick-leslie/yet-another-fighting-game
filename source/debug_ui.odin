package game

import clay "../libs/clay-odin"
import gk "game_kernel"
import "core:fmt"
import "core:unicode/utf8"
import psy "./physics"
import "core:time"
import "./utils"
import "./netcode"
@(require)import "core:log"
import "./rollback"


create_debug_ui_layout :: proc() -> clay.ClayArray(clay.RenderCommand) {
	clay.BeginLayout()

	if clay.UI()({
        layout = {
            sizing = { width = clay.SizingGrow(), height = clay.SizingGrow() },
            padding = { 10,10,10,10 },
            layoutDirection = .TopToBottom,
        },
	}) {
        round_top_ui()
		if clay.UI()({
			layout = {
	            sizing = {
					width = clay.SizingPercent(1),
					height = clay.SizingFit({}),
				 },
	            padding = { 10,10,10,10 },
				layoutDirection=.LeftToRight,
        	},
		}) {
			network_mannagment_ui()
			charecter_debug_ui(g.world.p1)
			charecter_debug_ui(g.world.p2)
		}
		clay.TextDynamic(
			fmt.tprintfln("combo counter:%d",g.world.combo_counter),
			clay.TextConfig({fontSize=20,letterSpacing=2,fontId=0,textColor={255,255,255,255}}),
		)
		//todo reduce the distance between stuff
		if g.p1_input_mannager.remote {
			clay.Text("p1 remote",clay.TextConfig({fontSize=20,letterSpacing=2,fontId=0,textColor={255,255,255,255}}))
		}
		if g.p2_input_mannager.remote {
			clay.Text("p2 remote",clay.TextConfig({fontSize=20,letterSpacing=2,fontId=0,textColor={255,255,255,255}}))
		}
		clay.Text("buffer p1",clay.TextConfig({fontSize=20,letterSpacing=2,fontId=0,textColor={255,255,255,255}}))
		input_history(g.world.p1_input_buffer)
		clay.Text("buffer p2",clay.TextConfig({fontSize=20,letterSpacing=2,fontId=0,textColor={255,255,255,255}}))
		input_history(g.world.p2_input_buffer)
		rollback_input_history(g.rollback_mannager)
		// clay.Text("net buffer p1",clay.TextConfig({fontSize=20,letterSpacing=2,fontId=0,textColor={255,255,255,255}}))
		// // network_input_hisory(g.p1_input_mannager.input_buffer)
		// clay.Text("net buffer p2",clay.TextConfig({fontSize=20,letterSpacing=2,fontId=0,textColor={255,255,255,255}}))
		// network_input_hisory(g.p2_input_mannager.input_buffer)
		//todo fix these to the left and right
	}

    return clay.EndLayout()
}
MAX_DISPLAYED_ROLLBACK_INPUTS :: 20
rollback_input_history :: proc(rollback_mannager:rollback.RollbackMannager($CU)) {
	// log.debug(rollback_mannager.current_frame)
	if clay.UI()({
		layout = {
			sizing = {
				width = clay.SizingGrow(),
				height = clay.SizingFit(),
			},
			padding = { 10,10,10,10 },
	    	layoutDirection = .LeftToRight,
		},
	}) {
		if clay.UI()({
			layout = {
				sizing = {
					width = clay.SizingGrow(),
					height = clay.SizingFit(),
				},
				padding = { 10,10,10,10 },
		    	layoutDirection = .TopToBottom,
			},
		}) {
			clay.Text("p1",clay.TextConfig({fontSize=20,letterSpacing=2,fontId=0,textColor={255,255,255,255}}))
			clay.Text("p2",clay.TextConfig({fontSize=20,letterSpacing=2,fontId=0,textColor={255,255,255,255}}))
		}
		for i:= rollback_mannager.current_frame-MAX_DISPLAYED_ROLLBACK_INPUTS;i<rollback_mannager.current_frame;i+=1 {
			// log.debug(i)
			if i < 0 {
				break
			}
			if clay.UI()({
				layout = {
					sizing = {
						width = clay.SizingGrow(),
						height = clay.SizingFit(),
					},
					padding = { 10,10,10,10 },
			    	layoutDirection = .TopToBottom,
				},
			}) {
				input_ui(rollback_mannager.input_buffers[i][0].input.input)
				input_ui(rollback_mannager.input_buffers[i][1].input.input)
			}
		}
	}
}

network_input_hisory :: proc(buffer:utils.Buffer(gk.INPUT_BUFFER_LENGTH,gk.InputWithFrame)) {
    if clay.UI()({
		layout = {
			sizing = {
				width = clay.SizingGrow(),
				height = clay.SizingFit(),
			},
      			padding = { 10,10,10,10 },
       		layoutDirection = .LeftToRight,
		},
	}) {
		i := buffer.index-1
		// todo infinite loop fix me its bc of not using mod
		for i != buffer.index {
	  		i = i %% len(buffer.buffer)
			input_ui(buffer.buffer[i].input)
	        i-=1
               if i %% len(buffer.buffer) == buffer.index {
                   break
               }
		}
	}
}

input_history :: proc(buffer:utils.Buffer(gk.INPUT_BUFFER_LENGTH,gk.Input)) {
	if clay.UI()({
		layout = {
			sizing = {
				width = clay.SizingGrow(),
				height = clay.SizingFit(),
			},
   			padding = { 10,10,10,10 },
    		layoutDirection = .LeftToRight,
		},
	}) {
		i := buffer.index-1
		// todo infinite loop fix me its bc of not using mod
		for i != buffer.index {
	  		i = i %% len(buffer.buffer)
			input_ui(buffer.buffer[i])
	        i-=1
            if i %% len(buffer.buffer) == buffer.index {
                break
            }
		}
	}
}




network_mannagment_ui :: proc() {
	if clay.UI(clay.ID("network_mannagment_layout"))({
		layout = {
			sizing = {
				width = clay.SizingGrow(),
				height = clay.SizingFit(),
			},
			padding = { 10,10,10,10 },
	  		layoutDirection = .LeftToRight,
		},

	}) {
		callback := proc "c" (d: clay.ElementId, pointerData: clay.PointerData, userData: rawptr) {
			if pointerData.state == clay.PointerDataInteractionState.PressedThisFrame {
				context = g_context
				now := time.now()
				log.debug("connect")
				netcode.send_message(
				    &g.network_session.udp,
					NetworkMessage {
						packet_version = MESSAGE_VERSION,
						frame = 1,
						message_type = RequestGameStart {
							character = 0,
							now = now,
						},
					},
					1,
				)
				// send_messsage(&g.network_mannager,NetworkMessage {
				// 	packet_version=MESSAGE_VERSION,
				// 	frame=-1,
				// 	message_type=RequestGameStart {
				// 		character=0,
				// 		now=now,
				// 	},
				// })
				// network_mannager_start_listening(&g.network_mannager)
			}
		}
		clay.OnHover(callback,nil)
		clay.Text("connect",clay.TextConfig({fontSize=20,letterSpacing=2,fontId=0,textColor={255,255,255,255}}))
		static_button("remap up",false,clay.TextConfig({fontSize=20,letterSpacing=2,fontId=0,textColor={255,255,255,255}}),remap_callback)
	}
}
remap_callback := proc "c" (d: clay.ElementId, pointerData: clay.PointerData, userData: rawptr) {
	// context = g_context
    if pointerData.state == clay.PointerDataInteractionState.PressedThisFrame {
        input_manager := &g.p1_input_mannager
        keyboard,ok := &input_manager.controls.(Keyboard)
        if ok {
            input_manager.inRemapMode = &keyboard.up_key
        }
    }
}
//todo add a controler support section
static_button :: proc($txt:string,in_focus:bool,txt_config:^clay.TextElementConfig,callback:proc "c" (d: clay.ElementId, pointerData: clay.PointerData, userData: rawptr)) {
    if clay.UI()({
		layout = {
			sizing = {
				width = clay.SizingFit(),
				height = clay.SizingFit(),
			},
			childAlignment = {
                x=.Center,
                y=.Center,
			},
		},

	}) {
       	clay.OnHover(callback,nil)
       	clay.Text(txt,txt_config)
	}
}

input_ui:: proc(input:gk.Input) {
	char_arr := [3]rune{} // todo check if this works
	switch input.dir {
	case .Neutral:
		char_arr[0] = '.'
		char_arr[1] = ' '
	case .Forward:
		char_arr[0] = '-'
		char_arr[1] = '>'
	case .Back:
		char_arr[0] = '<'
		char_arr[1] = '-'
	case .Down:
		char_arr[0] = 'V'
	case .DownBack:
		char_arr[0] = 'V'
		char_arr[1] = '/'
	case .DownForward:
		char_arr[0] = '\\'
		char_arr[1] = 'V'
	case .Up:
		char_arr[0] = '^'
	case .UpBack:
		char_arr[0] = '^'
		char_arr[1] = '\\'
	case .UpForward:
		char_arr[0] = '/'
		char_arr[1] = '^'
	}
	switch input.attack[0] {
	case nil:
		char_arr[2] = ' '
	case:
        switch input.attack[0].(gk.ButtonPress).button {
        case .None:
            char_arr[2] = ' '
    	case .Light:
    		char_arr[2] = 'L'
    	case .Medium:
    		char_arr[2] = 'M'
    	case .Heavy:
    		char_arr[2] = 'H'
    	case .Dash:
    		char_arr[2] = 'D'
    	case .Gun:
    		char_arr[2] = 'G'
     }
	}
	str := utf8.runes_to_string(char_arr[:],context.temp_allocator)
	clay.TextDynamic(
		str,
		clay.TextConfig({fontSize=20,letterSpacing=2,fontId=0,textColor={255,255,255,255}}),
	)
}

charecter_debug_ui :: proc(charecter:gk.CharecterBase($CU)) {
	//todo add id
	if clay.UI()({
		layout = {
			sizing = {
				//todo make it so this doesnt resize when we add -
				width = clay.SizingGrow(),
				height = clay.SizingFit({}),
			},
			layoutDirection=.TopToBottom,
			childGap = 5,
		},

	}) {
	    body := psy.unfix_body(charecter.body)
		clay.TextDynamic(
			fmt.tprintfln("Health:%d",charecter.health),
			clay.TextConfig({fontSize=20,letterSpacing=2,fontId=0,textColor={255,255,255,255}}),
		)
		clay.TextDynamic(
			fmt.tprintfln("Pos:%v, Vel:%v",body.position,body.velocity),
			clay.TextConfig({fontSize=20,letterSpacing=2,fontId=0,textColor={255,255,255,255},wrapMode=.None}),
		)
		state,_ := gk.charecter_get_current_state_frame(charecter)
		clay.TextDynamic(
			fmt.tprintfln("State: %s",state.name),
			clay.TextConfig({fontSize=20,letterSpacing=2,fontId=0,textColor={255,255,255,255}}),
		)
		clay.TextDynamic(
			fmt.tprintfln("hit_stun:%d",charecter.hit_stun_frames),
			clay.TextConfig({fontSize=20,letterSpacing=2,fontId=0,textColor={255,255,255,255}}),
		)
		clay.TextDynamic(
			fmt.tprintfln("block_stun:%d",charecter.block_stun_frames),
			clay.TextConfig({fontSize=20,letterSpacing=2,fontId=0,textColor={255,255,255,255}}),
		)
	}
}




measure_text :: proc "c" (
    text: clay.StringSlice,
    config: ^clay.TextElementConfig,
    userData: rawptr,
) -> clay.Dimensions {
    // clay.TextElementConfig contains members such as fontId, fontSize, letterSpacing, etc..
    // Note: clay.String->chars is not guaranteed to be null terminated
    return {
        width = f32(text.length * i32(config.fontSize)),
        height = f32(config.fontSize),
    }
}
