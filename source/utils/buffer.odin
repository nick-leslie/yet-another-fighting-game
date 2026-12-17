package utils
@(require) import "core:log"
// import "core:fmt"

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
    count:     int,
}

Ring_Error :: enum {
    None,   // zero value = success
    Empty,
    Full,
}

push :: proc(buffer:^Buffer($N,$T),item:T) -> T {
    old:= buffer.buffer[buffer.index]
    buffer.buffer[buffer.index] = item
    buffer.index += 1
    buffer.index = buffer.index %% len(buffer.buffer)
    return old
}

//todo add a ring buffer push
ring_push :: proc(rb: ^RingBuffer($N,$T), item: T) -> Ring_Error {
    if rb.count == N do return .Full
    push(&rb.inner, item)
    rb.count += 1
    return .None
}

ring_pop :: proc(rb: ^RingBuffer($N,$T)) -> (item: T, err: Ring_Error) {
    if rb.count == 0 do return item, .Empty
    item = rb.buffer[rb.read_index]
    rb.read_index = (rb.read_index + 1) %% N
    rb.count -= 1
    return item, .None
}

ring_peek :: proc(rb: ^RingBuffer($N,$T)) -> (item: T, err: Ring_Error) {
    if rb.count == 0 do return item, .Empty
    return rb.buffer[rb.read_index], .None
}

ring_len :: proc(buffer:^RingBuffer($N,$T)) -> int{
	return abs(buffer.index - buffer.read_index)
}
//todo fix me
insert_at_frame :: proc(buffer:^FrameTrackedBuffer($N,$T),item:T,frame:int) -> T{
    //pushing back into the past
    ensure(buffer.current_frame-frame <= len(buffer.buffer),"you cant push too far back into the past")
    buffer.index = frame %% len(buffer.buffer)
    // buffer.current_frame = frame

    old:= buffer.buffer[buffer.index]
    buffer.buffer[buffer.index] = item
    return old
}

get_at_frame :: proc(buffer:FrameTrackedBuffer($N,$T),frame:int) -> T {
	// fmt.ensuref(buffer.current_frame - frame <= cap(buffer.buffer),
 //    "can't search back %v frames, buffer holds %v",
 //    buffer.current_frame - frame, cap(buffer.buffer))
    index := frame %% N
    return buffer.buffer[index]
}
get_at_frame_prt :: proc(buffer:^FrameTrackedBuffer($N,$T),frame:int) -> ^T {
	// fmt.ensuref(buffer.current_frame - frame <= cap(buffer.buffer),
 //    "can't search back %v frames, buffer holds %v",
 //    buffer.current_frame - frame, cap(buffer.buffer))
    index := frame %% N
    return &buffer.buffer[index]
}
