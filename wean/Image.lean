import wean.ImageMaker

/-! Makes the image of a library: `image <folder of the library> <image> <what makes it anew, in words>`. -/

unsafe def main : List String → IO UInt32
  | [folder, output, anew] => do
    ImageMaker.ofFolder folder output anew
    return 0
  | _ => do
    IO.eprintln "image <folder of the library> <image> <what makes it anew>"
    return 2
