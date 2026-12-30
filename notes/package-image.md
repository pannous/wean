# An image of a package  

A module file holds objects whose pointers are counted from an address that a program of wean cannot give it, so each run reads the file and moves its pointers. An image holds the objects of many files as they lie in this program's memory, at the place where they are mapped: nothing is read before it is asked for, and what is mapped is the system's to take back. `library.image` is that for Lean's library; a package gets one of its own, with all that it imports.  

`import Mathlib` in a plain file, with addresses of 64 bits (Linux x86_64 with 4 processors, the lowest of three, `notes/cloud/results/address-width.md`):  

| | with its image | without | Lean |  
|---|---|---|---|  
| alone | 5.8 s, 461 MB of its own | 15.1 s, 6273 MB | 3.9 s, 432 MB |  
| with `exact?` | 31.5 s, 2072 MB | 36.9 s, 7886 MB | 15.1 s, 2274 MB |  

The image takes 21 to 29 s and 1.4 GB of memory to make, and 5.7 GB of disk.  

On a Mac (M2 Pro, 32 GB, `test/backend/mathlib.sh`), with other work beside it:  

| | with its image | without | Lean |  
|---|---|---|---|  
| alone, files in memory | 5.0 s | 16.8 s | 7.2 s |  
| alone, each run reads its files from the disk | 15.7 s | | 26.5 s |  
| with `exact?`, partly from the disk | 32.1 s | 33.4 s | 32.2 s |  
| memory of its own, alone | 437 MB | 6253 MB | 838 MB |  
| memory of its own, with `exact?` | 2047 MB | 7863 MB | 2678 MB |  

On GitHub's Macs, whose disk is slow and whose memory does not hold all files, the lowest of three, each kind after the other:  

| | with its image | without | Lean |  
|---|---|---|---|  
| Apple M1, 7 GB: alone | 25.9 s | 105.3 s | 173.6 s |  
| Apple M1, 7 GB: with `exact?` | 94.4 s | 229.7 s | 224.2 s |  
| Intel, 14 GB: alone | 14.7 s | 66.5 s | 74.9 s |  
| Intel, 14 GB: with `exact?` | 85.6 s | 178.7 s | 141.0 s |  

What is mapped is the first that a system short of memory takes back, and it is read again when it is asked for. So where the memory is full a run with the image waits for the disk, as Lean does with its own mapped files: up to 223 s with `exact?`, and Lean 157 s, at 25 to 40 s of a processor. Without the image the memory is the process's own.  

## Who makes it, and when  

```bash
lake env lean --write-image=Mathlib    # in a package that has Mathlib, or in Mathlib itself
```

Nobody else makes one, for it takes as much disk again as the files.  

- `lean` makes it, for it reads module files anyway, knows by `LEAN_PATH` where they are, and has the memory laid out as every other `lean` will have it: what is free there is free where the image is used. `lake env` says the path, as for each other call of `lean` in a package.  
- **It is named by a module, not by a folder.** What the image has to hold is what `import Mathlib` reads. A folder holds more (tests, what was built once), and a package's own modules, which change each hour, would make an image stale that is to serve for months. A module of the package in work is named by who wants that.  
- A target of lake would need a change in Lean's lake, and an entry in the package would be there for Lean too, which has no such switch.  

## Where it lies on the disk  

Beside the folder where the named module was found, with that folder's name: `…/mathlib/.lake/build/lib/lean.wide.image` for `…/mathlib/.lake/build/lib/lean`. So it belongs to the package that it was made for, serves each package that has this one below it, and goes when that is cleaned. Each width has a name of its own, for an image of one is nothing to the other.  

A program looks for it beside each folder of `LEAN_PATH` when it reads its first module file that is not the library's. An index in the image says for each file where its objects are; it names the files from the image's own place on, so a folder that is moved whole keeps its image.  

## Where it lies in the memory  

From the top down: the image of the library, then the images of packages, each right below the one before, then nothing, and from the bottom up the program's own heap.  

- An image has one place, for its pointers are made for that. Whoever makes one takes the place below all that are there on his path, and leaves out every module that one of these has already. So images on one path never meet, and a package on Mathlib has a small one below Mathlib's.  
- Two that were made on different paths may ask for the same place. The first on the path has it; the other is not used, and that is said aloud with both names.  
- **A program keeps a third of the memory for itself** (`keptForPrograms`): 5.3 of 16 GB, 1.3 of 4. An image that would leave less is refused when it is made, with the sizes. With wide addresses this lets 8.7 GB of packages stand beside the library's 2.0; Mathlib with all its packages takes 5.7.  

## When a file is another  

Size and time of each file are compared as it is asked for. The first one that is no longer the file that the image was made of is named aloud, once for each image, with what makes the image anew; it and every other such file is read as without an image. The same is said of `library.image`. A module that no image has is read silently: nobody said that it would be there.  

An image that another layout of objects or another width wrote has another mark, and one that is cut short another size: it is not used, and that is said.  

The answers are the same with and without an image: a region says of a file the same in both cases, and only who asks where in the memory it lies sees a difference.  

## How it is made  

1. The module and what it imports, each after its own imports: the order in which an import reads them, so the disk is read forwards.  
2. The size of each file's objects. With wide addresses it is that of the file; with narrow ones they are made once, measured and given back.  
3. From these, the place of each and the size of the index: so the image's own place is known before anything is written.  
4. Each file's objects are made at their place and written. What is written is then mapped from the image itself, so making it takes little memory of its own, however large it is.  
5. It gets its name when it is whole. Who has the one before still mapped keeps it.  

The library's image is made by the same code, by `wean/Image.lean`, which takes all modules of a folder and has the whole memory for itself.  
