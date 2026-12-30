package rollback

import "../utils"
import gk "../game_kernel"

MAX_REMOTE_INPUTS :: 20

input_handler :: struct {
    // this buffer is a mix of predicted and real inputs that should be handded to the simulation
    input_buffers: [2]utils.FrameTrackedBuffer(MAX_ROLLBACK_FRAMES_STORED,Maybe(gk.InputWithFrame)),
    remote_index:int,
    remote_input_queue:utils.RingBuffer(MAX_REMOTE_INPUTS,gk.InputWithFrame),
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
drain_remote_input_queue_and_correct_buffer :: proc (input_handler:^input_handler) -> int {
    earlyest_mistake := max(int)
    for utils.ring_peek(input_handler.remote_input_queue) != nil {
        item,err := utils.ring_pop(&input_handler.remote_input_queue)
        if err != .None {
            assert(false,"this should be handled")
        }
        if item.frame < earlyest_mistake {
            earlyest_mistake = item.frame
        }
        utils.insert_at_frame(&input_handler.input_buffers[input_handler.remote_index],item,item.frame)
    }
    return earlyest_mistake
}

get_remote_input :: proc(frame:int) -> gk.Input {

    return gk.Input {}
}
