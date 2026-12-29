package rollback

import "../utils"
import gk "../game_kernel"

MAX_REMOTE_INPUTS :: 20

input_handler :: struct {
    input_buffers: [2]utils.FrameTrackedBuffer(MAX_ROLLBACK_FRAMES_STORED,gk.InputWithFrame),
    remote_input_handler: struct {
        remote_player_index:int,
        remote_input_queue:utils.RingBuffer(MAX_REMOTE_INPUTS,gk.InputWithFrame)
    },
    last_farme:int,
    local_index:int
}


add_local_input :: proc(input_handler:^input_handler,frame:int,input:gk.Input) {
    utils.insert_at_frame(&input_handler.input_buffers[input_handler.local_index],gk.InputWithFrame {
        frame,
        input,
    },frame)
}


// drain the remote input queue here
drain_remote_input_queue :: proc (input_handler:^input_handler) -> int {

}

get_remote_input :: proc(input_handler:input_handler) -> gk.Input {
    return gk.Input {}
}
