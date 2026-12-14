package utils
@(require) import "core:log"
import "core:fmt"

Buffer :: struct($N:int,$T:typeid) {
    buffer:[N]T,
    index:int,
}

FrameTrackedBuffer :: struct($N:int,$T:typeid) {
    using inner:Buffer(N,T),
    current_frame:int,
}

RingBuffer :: struct($N:int,$T:typeid) {
	using inner: Buffer(N,T),
	read_index:int,
}

push :: proc(buffer:^Buffer($N,$T),item:T) -> T {
    old:= buffer.buffer[buffer.index]
    buffer.index += 1
    buffer.index = buffer.index %% len(buffer.buffer)
    buffer.buffer[buffer.index] = item
    return old
}

ring_pop :: proc(buffer:^RingBuffer($N,$T)) -> T {
	item := buffer.buffer[buffer.read_index]
	buffer.read_index+=1
	buffer.read_index = buffer.read_index %% len(buffer.buffer)
	if buffer.read_index == buffer.index {
		if ODIN_DISABLE_ASSERT == true {
			assert(false,"not consuming fast enough")
		}
	}
	return item
}

ring_peek ::proc(buffer:^RingBuffer($N,$T)) -> T {
	return buffer.buffer[buffer.read_index]
}

ring_len :: proc(buffer:^RingBuffer($N,$T)) -> int{
	return abs(buffer.index - buffer.read_index)
}
//todo fix me
insert_at_frame :: proc(buffer:^FrameTrackedBuffer($N,$T),item:T,frame:int) -> T{
    //pushing back into the past
    ensure(buffer.current_frame-frame <= len(buffer.buffer),"you cant push too far back into the past")
    buffer.index = frame %% len(buffer.buffer)
    buffer.current_frame = frame

    old:= buffer.buffer[buffer.index]
    buffer.buffer[buffer.index] = item
    return old
}

get_at_frame :: proc(buffer:FrameTrackedBuffer($N,$T),frame:int) -> T {
	fmt.ensuref(buffer.current_frame - frame <= cap(buffer.buffer),
    "can't search back %v frames, buffer holds %v",
    buffer.current_frame - frame, cap(buffer.buffer))
    index := frame %% N
    return buffer.buffer[index]
}
get_at_frame_prt :: proc(buffer:^FrameTrackedBuffer($N,$T),frame:int) -> ^T {
	fmt.ensuref(buffer.current_frame - frame <= cap(buffer.buffer),
    "can't search back %v frames, buffer holds %v",
    buffer.current_frame - frame, cap(buffer.buffer))
    index := frame %% N
    return &buffer.buffer[index]
}
