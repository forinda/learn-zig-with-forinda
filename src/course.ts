// The course: its 13 parts in order, what each is about, and the "I can ..." competencies it builds (Backward
// Design: competencies first, then the evidence, then the lessons). Every lesson's frontmatter `competency` is
// one of its part's (tests/pages.test.ts). Part titles match src/groups.ts; slugs are the folders under
// src/pages/learn/.

/** `art`: the part's illustration in public/art (the course map shows it), when it has one. */
export type Part = { slug: string; title: string; summary: string; competencies: string[]; art?: string }

export const parts: Part[] = [
  {
    slug: 'start',
    title: 'Start',
    summary: 'Install Zig, write your first program, build, run and test it, and learn to read the compiler.',
    art: '/art/agama-hello.svg',
    competencies: [
      'I can install Zig 0.17 and check its version',
      'I can create, build, run and test a Zig project',
      'I can read a compiler error and fix the code it points to',
    ],
  },
  {
    slug: 'basics',
    title: 'Basics',
    summary: 'Values, types, decisions, loops, functions, arrays, slices and text: a rider moving along a road.',
    art: '/art/agama-road.svg',
    competencies: [
      'I can store values in constants and variables of the right type',
      'I can make decisions and repeat work with if, while and for',
      'I can write functions that take and return values',
      'I can work with arrays, slices and text',
    ],
  },
  {
    slug: 'structure',
    title: 'Structure',
    summary: 'Structs, enums, unions, optionals and errors: the rider, the course and the race as types.',
    art: '/art/agama-structure.svg',
    competencies: [
      'I can model the game with structs, enums and tagged unions',
      'I can handle missing values with optionals and failures with errors',
      'I can write tests for the code I write',
    ],
  },
  {
    slug: 'memory',
    title: 'Memory',
    summary:
      'Talking to the terminal, the stack and the heap, allocators, defer and errdefer, lists and maps: a game that listens, with a field that grows.',
    art: '/art/agama-memory.svg',
    competencies: [
      'I can read what the player types and write to stdout and stderr',
      'I can choose between the stack and an allocator',
      'I can free what I allocate with defer and errdefer',
      'I can find a memory leak with a test',
    ],
  },
  {
    slug: 'data-structures',
    title: 'Data structures and algorithms',
    summary:
      'Ring buffers, queues, sorting, searching, prefix sums, bit sets, text search, edit distance, tries, graphs and topological sort, each where the race needs it.',
    art: '/art/agama-data.svg',
    competencies: [
      'I can pick the right data structure for a job and say why',
      'I can sort and search, and measure what they cost',
      'I can solve a problem with prefix sums, windows or dynamic programming',
      'I can find a route through a graph',
    ],
  },
  {
    slug: 'terminal-game',
    title: 'A terminal game',
    summary:
      'Files and pointers, escape codes, keys as they are pressed and a fixed-timestep loop: the race becomes playable.',
    art: '/art/agama-game.svg',
    competencies: [
      'I can split a program into files and pass pointers between them',
      'I can read keys from the terminal as they are pressed',
      'I can draw a frame of text and redraw it smoothly',
      'I can run a game loop at a fixed timestep',
    ],
  },
  {
    slug: 'chance-and-computer-riders',
    title: 'Chance and computer riders',
    summary:
      'Seeded randomness and computer riders that choose for themselves, kept small: a race that differs each time, and can be replayed.',
    art: '/art/agama-chance.svg',
    competencies: [
      'I can use seeded randomness and still test my program',
      'I can give computer riders simple rules to decide what to do',
    ],
  },
  {
    slug: 'file-io',
    title: 'File I/O',
    summary: 'Files, readers and writers, JSON, versions and migrations, safe writes: a career that persists.',
    competencies: ['I can read and write files safely', 'I can save data in a file format of my own, text or binary'],
  },
  {
    slug: 'build-system',
    title: 'The build system',
    summary: 'build.zig, options, several programs, modules, generated files, dependencies and cross-compiling.',
    competencies: [
      'I can describe a project in build.zig with several programs and modules',
      'I can add a dependency and build for another operating system',
    ],
  },
  {
    slug: 'c-libraries',
    title: 'C libraries',
    summary: 'Call C from Zig, link and compile C code, and wrap a C API: results and records in SQLite.',
    competencies: ['I can call a C library from Zig', 'I can compile C code with build.zig and wrap its API safely'],
  },
  {
    slug: 'networking',
    title: 'Networking',
    summary:
      'TCP connections, many clients at once with std.Io, HTTP by hand and with std.http, and WebSocket frames bit by bit.',
    competencies: [
      'I can explain how a message crosses a network: layers, addresses, subnets and ports',
      'I can serve many clients at once over TCP',
      'I can read and write a binary protocol: byte order, bit fields and framing',
    ],
  },
  {
    slug: 'socket-io',
    title: 'Socket.IO and a web server',
    summary: 'Engine.IO and Socket.IO built in Zig, served by a web server of your own: the race, live, in a browser.',
    competencies: [
      'I can implement a real protocol from its specification',
      'I can write generic code with comptime',
      'I can build a web server that pushes live updates to browsers',
    ],
  },
  {
    slug: 'shipping',
    title: 'Shipping',
    summary: 'Profiling, making it faster where it matters, release builds for every system, and handing it over.',
    competencies: ['I can measure a program and speed it up where it matters', 'I can ship a program for every system'],
  },
]

/** A project after the parts: its own program, built the same way (concept pages, step code, lessons). `code`: the
 * folder under code/projects/ (its steps in steps/, diffs in diffs/); `buildsOn`: the slugs of the parts it uses. */
export type Project = Part & { code: string; buildsOn: string[] }

export const projects: Project[] = [
  {
    slug: 'kv-database',
    code: 'kv',
    title: 'A key-value database',
    summary:
      'An append-only log, an index, crash recovery and compaction: what goes on inside a database, small enough to read.',
    art: '/art/agama-kv.svg',
    buildsOn: ['file-io', 'memory', 'data-structures', 'build-system'],
    competencies: ['I can store data so it survives a crash', 'I can design a storage engine and its API'],
  },
  {
    slug: 'redis-server',
    code: 'redis',
    title: 'A Redis-compatible server',
    summary:
      'The protocol redis-cli speaks, commands, expiring keys, data kept in your own database, and pipelining: a server real clients use.',
    art: '/art/agama-redis.svg',
    buildsOn: ['networking', 'socket-io', 'memory'],
    competencies: [
      'I can implement a protocol that existing clients speak',
      'I can build a server that keeps state for many clients',
    ],
  },
  {
    slug: 'interpreter',
    code: 'ride',
    title: 'An interpreter',
    summary:
      "A small language that looks like Python, for writing computer riders' tactics: a lexer, a parser, a checker, a tree-walker and a bytecode machine, then scripts racing in Tour.",
    art: '/art/agama-ride.svg',
    buildsOn: ['file-io', 'structure', 'data-structures', 'chance-and-computer-riders'],
    competencies: [
      'I can turn text into a program a computer can run',
      'I can make an interpreter fast and safe to embed',
    ],
  },
  {
    slug: 'version-control',
    code: 'zit',
    title: 'Version control',
    summary:
      'zit keeps history the way git does: objects named by their hashes, trees, commits, branches, diffs and packfiles, in a .git folder git itself reads.',
    art: '/art/agama-zit.svg',
    buildsOn: ['file-io', 'data-structures', 'memory'],
    competencies: [
      'I can store data so that its name proves its contents',
      "I can read and write a real tool's file formats",
    ],
  },
  {
    slug: 'emulator-and-kernel',
    code: 'rv',
    title: 'An emulator and a kernel',
    summary:
      'A RISC-V computer in Zig, then a kernel for it written in Zig: instructions, memory-mapped devices, traps, a timer and processes taking turns, checked on QEMU too.',
    art: '/art/agama-rv.svg',
    buildsOn: ['structure', 'file-io', 'build-system', 'socket-io'],
    competencies: [
      'I can build a computer in software, instruction by instruction',
      'I can write code that runs with no operating system beneath it',
    ],
  },
  {
    slug: 'neural-network',
    code: 'neuro',
    title: 'A neural network',
    summary:
      "The mathematics of learning from multiplication up, NumPy's arrays and pandas' tables written in Zig, and a network that tags parts of speech and writes sentences.",
    art: '/art/agama-neuro.svg',
    buildsOn: ['basics', 'structure', 'memory', 'chance-and-computer-riders'],
    competencies: [
      'I can work out and check the mathematics a network learns with',
      'I can work with arrays and tables of data without a library',
      'I can train a model and judge how good it is',
    ],
  },
  {
    slug: 'protocols',
    code: 'net',
    title: 'Protocols from scratch',
    summary:
      'DNS, TLS, congestion control, HTTP/2 and QUIC, each read off the wire and written from its specification: the protocols every program uses and few people have opened.',
    art: '/art/agama-protocols.svg',
    buildsOn: ['networking', 'memory', 'structure'],
    competencies: [
      'I can implement a network protocol from its specification',
      'I can explain why a protocol is shaped the way it is, and measure it',
    ],
  },
]

/** The stages of Maths for graphics, beside the course: angles, vectors, motion and colour, and drawing with them. All
 * the stages are steps of one program (code/projects/gfx). */
export const maths: Project[] = [
  {
    slug: 'angles',
    code: 'gfx',
    title: 'Angles',
    summary:
      'Distance, radians, sine and cosine, which way something is, waves, and turning: from a triangle on paper to a ship that spins in your terminal.',
    buildsOn: ['basics', 'structure'],
    competencies: [
      'I can measure distances and angles, and turn one into the other',
      'I can place a point on a circle with sine and cosine',
      'I can tell which way something is, and which way to turn towards it',
      'I can make things bob, pulse and ripple with a wave',
      'I can turn a whole drawing by any angle, round any point',
    ],
  },
  {
    slug: 'vectors',
    code: 'gfx',
    title: 'Vectors',
    summary:
      'Arrows that say how far and which way: the way to a target, adding speeds and pushes, moving equally fast in every direction, telling front from behind and left from right, the first solid shapes in 3D, and what hits what.',
    buildsOn: ['basics', 'structure'],
    competencies: [
      'I can move things by adding and stretching arrows',
      'I can move things equally fast in every direction, and stop them at a target',
      "I can use the dot product to tell what's in front, what's in view and how bright a surface is",
      'I can use the cross product to tell left from right, fill a triangle and find the way a side faces',
      'I can tell what hits what, even between two frames, and make it bounce',
    ],
  },
  {
    slug: 'transforms',
    code: 'gfx',
    title: 'Transforms',
    summary: 'What a matrix is, and how one matrix scales, turns and moves a whole drawing, camera included.',
    buildsOn: ['basics', 'structure'],
    competencies: [
      'I can multiply matrices by hand, and say which sizes fit and what a row and a column mean',
      'I can scale, turn, mirror and slant a drawing with one matrix, in the right order',
      'I can put moves, turns, scaling and a camera into one matrix, and undo them',
      'I can build a drawing from parts that hang on each other, and work out where each one is',
      'I can turn things in space without locking up, and go smoothly from one position to another',
    ],
  },
  {
    slug: 'motion',
    code: 'gfx',
    title: 'Motion',
    summary: 'Things that move by themselves: falling, orbiting, easing, springs, roads, bounces and hunts.',
    buildsOn: ['basics', 'structure'],
    competencies: [
      'I can make things fall and jump the way I want, the same at every frame rate',
      'I can step something through time without it gaining speed from nothing, and test that over a long run',
      'I can move anything from A to B so that it feels right, along a straight or a bent path',
      'I can let something follow a goal with a spring, and choose how much it wobbles',
      'I can make a smooth road through any points, and drive along it at an even speed',
      'I can make balls that come to rest and enemies that hunt, and choose how hard they are to escape',
    ],
  },
  {
    slug: 'colour',
    code: 'gfx',
    title: 'Colour',
    summary:
      'What a colour is to a computer: three lights, three numbers, a point in a cube, how much light the numbers really give, palettes that go together, and glass, fog and nightfall.',
    buildsOn: ['basics', 'structure'],
    competencies: [
      'I can read, write and mix colours as three numbers, and show them in a terminal',
      'I can mix colours by their light, and tell when to work with light and when with numbers',
      'I can describe colours by lightness, strength and hue, and build shades and palettes from them',
      'I can lay see-through colours over each other, and make fog, shadows and nightfall',
    ],
  },
  {
    slug: 'drawing',
    code: 'gfx',
    title: 'Drawing',
    summary:
      'Pictures made by your own code, pixel by pixel: straight lines with whole numbers, filled triangles, a road in perspective, things in front of each other, and light and shade, up to a road over hills at sunset.',
    buildsOn: ['basics', 'structure'],
    competencies: [
      'I can draw straight lines on pixels with whole numbers, and save a picture that other programs can open',
      "I can fill triangles, run their corners' colours into each other, and join them without gaps",
      'I can turn places in space into pixels, and draw a road that runs to the horizon',
      'I can draw things in any order, and still have the nearest one in front at every pixel',
      'I can light a scene: how bright each surface is, from the way it faces, and flat triangles that look round',
    ],
  },
  {
    slug: 'pixel-art',
    code: 'gfx',
    title: 'Pixel art',
    summary:
      'A small editor for pixel art in your terminal, built step by step: sprites written as text, small square pixels, and a rider to start with.',
    buildsOn: ['basics', 'structure'],
    competencies: [
      'I can write small pictures as text, stamp them over a background, and show two pixels in each character of a terminal',
      "I can build an editor that's steered with keys, test it by typing, and send the terminal only the cells that changed",
      'I can draw circles with whole numbers, fill any shape without the paint running out, and draw in a mirror',
      'I can give any program undo and redo with a list of changes, and test it with random keys',
      'I can draw something that moves in a few frames, and play them at the same speed on any computer',
      'I can save my drawings in a format of my own, read them back without trusting the file, and use them in a game',
    ],
  },
  {
    slug: 'image-processing',
    code: 'gfx',
    title: 'Image processing',
    summary:
      'Take a photo and get something out of it: grey, brightness, sizes, blur, edges and few colours, until your program counts the coins on a table.',
    buildsOn: ['basics', 'structure'],
    competencies: [
      'I can read a photo from a file, cut, flip and turn it, and make it grey the way eyes see it',
      'I can read a photo from its histogram, give it more contrast, and find the best cut between dark and bright',
      "I can make a photo larger without squares, and smaller without patterns that aren't in it",
      'I can blur and sharpen a photo with a small table of weights, and do a wide blur in two quick passes',
      'I can find the outlines in a photo, one pixel wide, without noise and without gaps',
      'I can show a photo with only a few colours, and let the program find out which ones it needs',
      "I can count the things in a photo, and say where they are and what my program can't do",
    ],
  },
  {
    slug: 'terminal',
    code: 'gfx',
    title: 'Terminal',
    summary:
      'Letters, dots, colours, progress bars and charts that move, and at the end an app in the terminal that you really use.',
    buildsOn: ['basics', 'structure'],
    competencies: [
      "I can draw a photo and a turning shape with letters, bright where there's light",
      'I can draw thin lines and photos in a terminal, with eight dots in each character',
      'I can use colours in every terminal, and my program is just as clear without them',
      'I can show how far a long job is and how long it still takes, in a terminal and in a log',
      'I can draw charts in a terminal that follow running numbers and have an axis you can read',
      'I can split a terminal window into panels that fit at every size, and steer them with the keys',
      'I can build an app for the terminal that works and draws at the same time, and leaves the terminal in order even after a crash',
    ],
  },
]

/** The stages of AI from scratch, beside the course: from functions to a language model. The new steps are in code/projects/ai;
 * the neural network project has the others. */
export const ai: Project[] = [
  {
    slug: 'maths-for-ai',
    code: 'ai',
    title: 'Maths for AI',
    summary:
      'Read a formula, turn it into code, and check it: functions and their graphs, what e and the logarithm are for, how steep a curve is at a point, what a matrix does to a space, the way downhill with many numbers at once, and the area under a curve.',
    buildsOn: ['basics', 'structure'],
    competencies: [
      "I can read a function's graph, turn a formula into code, and undo a power with a logarithm",
      'I can work out how steep a function is with the rules, the chain rule included, and check it by measuring',
      'I can say what a matrix does to a space, join several into one, and tell when something gets lost',
      'I can work out a gradient, say which way it points, and walk downhill along it',
      'I can tell from how a curve bends how large a step downhill may be',
      'I can find the directions in which data differs most, and look at many dimensions in a flat picture',
      'I can add up an area from strips, and say what a density has to do with chance',
    ],
  },
  {
    slug: 'statistics',
    code: 'ai',
    title: 'Statistics',
    summary:
      'Numbers by chance, and what you can learn from them: why averages settle down, how fast, what evidence does to a belief, which numbers fit the data best, and how sure you can be of a result.',
    buildsOn: ['basics', 'structure'],
    competencies: [
      'I can draw numbers by chance, and say how far their average is from the truth',
      "I can work out how much a piece of evidence changes what's likely",
      'I can find the numbers that make data most probable, and say where a loss comes from',
      'I can say how sure a measured result is, and whether one model is really better than another',
    ],
  },
  {
    slug: 'learning-from-data',
    code: 'ai',
    title: 'Learning from data',
    summary:
      'Simple models that learn from tables: a line through data, exactly or step by step, a border between yes and no, fair results on rows the model has never seen, what to do when a model learns the noise, trees that vote, and honest numbers when one answer is rare.',
    buildsOn: ['basics', 'structure'],
    competencies: [
      'I can fit a line or a plane to data, exactly and by walking downhill, and say why inputs get scaled',
      'I can teach a neuron to answer yes or no, and say what its border and its loss mean',
      'I can split data into parts to learn, to choose and to report, and find what leaks from one to another',
      'I can see when a model learns the noise, tell bias from variance, and choose the right cure',
      'I can grow a decision tree from its best questions, and say why a forest beats its trees',
      'I can measure a model when one answer is rare, and draw the line between yes and no by what mistakes cost',
    ],
  },
  {
    slug: 'deeper-networks',
    code: 'ai',
    title: 'Deeper networks',
    summary:
      'What it takes to train a network of any depth: a graph that finds all slopes by itself, steps that suit each weight, layers that stay in range, and a road past each of them.',
    buildsOn: ['basics', 'structure'],
    competencies: [
      'I can build a graph that finds the slopes of any calculation, and check them against measured ones',
      'I can train a network in small batches, and say what momentum and Adam do with the slopes',
      'I can use dropout and layer normalisation, and measure whether they help',
      'I can train a network with dozens of layers, and show where its slopes vanish without residual connections',
    ],
  },
  {
    slug: 'images',
    code: 'ai',
    title: 'Images',
    summary:
      'Networks that see: pictures as numbers, a plain network that reads digits, filters that find the same thing everywhere, a deeper network for colour photos, and a look at its mistakes.',
    buildsOn: ['basics', 'structure', 'file-io'],
    competencies: [
      'I can read a file of pictures by its description, and say what a network gets to see of them',
      'I can train a network on tens of thousands of pictures, keep it in a file, and say what its result is worth',
      'I can build a network with filters and pooling, count its weights, and test whether it copes with pictures that move',
      'I can train a deeper network with filters on colour photos, make more examples out of the ones I have, and share the work among threads',
      'I can find out what a network gets wrong and where it looks, and let it name what is in a picture of my own',
    ],
  },
  {
    slug: 'words',
    code: 'ai',
    title: 'Words',
    summary:
      'How text becomes numbers: pieces that a program finds by itself, and a network that reads them one by one and remembers, and why it still forgets.',
    buildsOn: ['basics', 'structure', 'memory'],
    competencies: [
      'I can build a tokenizer that learns its pieces from a text, and gets every text back byte for byte',
      'I can build a network that reads a text of any length into a memory, and send slopes back through time',
      'I can explain why slopes fade or explode through time, measure how far back a network remembers, and clip its slopes',
    ],
  },
  {
    slug: 'attention',
    code: 'ai',
    title: 'Attention',
    summary:
      'How every word looks back at the words that matter to it, with several heads at once, how it knows where each word stands, blocks that build on each other, and a tiny GPT that writes.',
    buildsOn: ['basics', 'structure', 'memory'],
    competencies: [
      'I can build an attention head, explain its questions, labels and values, and keep every word from looking ahead',
      'I can split attention into several heads without more weights, and find out what each one looks for by switching it off',
      'I can tell a network where each word stands, with learned vectors or by turning, and say which of them works in longer texts',
      'I can build a transformer block, stack it, and show by measuring what each of its parts is good for',
      'I can build a small GPT from nothing but numbers, and prove with checks that it does what it should',
    ],
  },
  {
    slug: 'stories',
    code: 'ai',
    title: 'Stories',
    summary: 'Two million short stories made plain, a grammar rule a network finds for itself, a training batch 78 times faster, how a trained model picks its next word, and a cache that stops it reading the whole story again.',
    buildsOn: ['basics', 'structure', 'memory'],
    competencies: [
      'I can take a large text apart, make it plain, and turn it into pieces fast enough to use',
      'I can run a long training job, read its curve, and say honestly what it reached',
      'I can tell whether a network learned a rule or learned the examples, by holding a pair back',
      'I can find what a program is actually waiting for, and make that faster instead of what looks slow',
      'I can choose how a model picks its next word, and say what each setting costs',
      'I can keep work a program would otherwise repeat, and prove the answer did not change',
    ],
  },
  {
    slug: 'assistant',
    code: 'ai',
    title: 'Assistant',
    summary:
      'A model that writes stories does not do what it is told. Going on training with instructions and answers, scoring only the answer, training a small change beside frozen weights, and measuring whether obedience really went up.',
    buildsOn: ['basics', 'structure', 'memory'],
    competencies: [
      'I can go on training a model for a new job, and measure whether it actually got better at it',
      'I can train a small change beside frozen weights, and tell a real improvement from a falling loss',
      'I can train on preferences, and notice when a rising score is being paid for somewhere else',
      'I can store a model in four bits a weight and say exactly what it cost',
      'I can write a scoring guide, build a judge against it, and report what the judge is worth without flattering it',
    ],
  },
  {
    slug: 'engineer',
    code: 'ai',
    title: 'Engineer',
    summary:
      'A model nobody can reach is not a product. Putting it behind a server, sending each word as it is written, sharing one set of weights between readers, and finding out how many of them one machine holds.',
    buildsOn: ['memory', 'networking'],
    competencies: [
      'I can serve a model over HTTP, stream its words, and say how many readers one machine holds',
    ],
  },
]


/**
 * The stages of Contests, in order. Each one is a body of technique rather than one growing program, so unlike the
 * other tracks its steps do not build on each other and it keeps no diffs: a diff from Dijkstra to Bellman-Ford is
 * a rewrite, not a lesson. Guide part 5 teaches the groundwork (sorting, binary search, windows, graphs); every
 * stage here starts where that left off.
 */
export const contests: Project[] = [
  {
    slug: 'budgets',
    code: 'contests',
    title: 'Problems and budgets',
    summary:
      'Reading constraints to pick a complexity budget, what a hundred million operations really costs when you measure it, reading input fast without an allocator in the hot loop, testing a solution against your own cases, and when a constant factor beats a better complexity.',
    buildsOn: ['basics', 'memory', 'data-structures', 'file-io'],
    competencies: [
      'I can read a problem\u2019s constraints and say which complexities will fit',
      'I can measure what my program costs instead of guessing',
      'I can read large input quickly in Zig',
      'I can test a solution against cases I wrote myself',
      'I can tell when a worse complexity still wins at the sizes in front of me',
    ],
  },
  {
    slug: 'disjoint-sets',
    code: 'contests',
    title: 'Disjoint sets',
    summary:
      'Union-find: joining groups, asking what belongs with what, union by size and path compression, why the cost is almost constant, and Kruskal\u2019s minimum spanning tree as the payoff.',
    buildsOn: ['data-structures', 'memory'],
    competencies: [
      'I can keep track of which things belong to the same group',
      'I can explain why union-find is almost constant per operation',
      'I can build a minimum spanning tree with Kruskal',
    ],
  },
  {
    slug: 'range-queries',
    code: 'contests',
    title: 'Range queries',
    summary:
      'Asking about a stretch of an array over and over: prefix sums revisited, Fenwick trees, segment trees, lazy propagation for range updates, and sparse tables where the question repeats harmlessly.',
    buildsOn: ['data-structures', 'memory'],
    competencies: [
      'I can answer range sums with updates in logarithmic time',
      'I can build a segment tree and extend it to range updates',
      'I can choose between a Fenwick tree, a segment tree and a sparse table',
    ],
  },
  {
    slug: 'shortest-paths',
    code: 'contests',
    title: 'Shortest paths',
    summary:
      'BFS on an unweighted graph, 0-1 BFS with a deque, Dijkstra with a binary heap, Bellman-Ford and the negative cycles it finds, and Floyd-Warshall for every pair at once.',
    buildsOn: ['data-structures', 'structure'],
    competencies: [
      'I can find shortest paths with the right algorithm for the weights',
      'I can implement Dijkstra with a heap and say what it costs',
      'I can detect a negative cycle',
    ],
  },
  {
    slug: 'flows',
    code: 'contests',
    title: 'Flows and matching',
    summary:
      'How much can get through a network: augmenting paths, Edmonds-Karp, the min cut that equals the max flow, and bipartite matching as the case that turns up most. Nothing later depends on this stage.',
    buildsOn: ['data-structures', 'structure'],
    competencies: [
      'I can compute a maximum flow and read off its minimum cut',
      'I can model a matching problem as a flow',
    ],
  },
  {
    slug: 'dynamic-programming',
    code: 'contests',
    title: 'Dynamic programming',
    summary:
      'The families rather than a list of problems: knapsack, longest increasing subsequence, grids, intervals, subsets with bitmasks, and digits. Each one written as a recurrence first and a loop second.',
    buildsOn: ['basics', 'data-structures', 'memory'],
    competencies: [
      'I can turn a problem into a recurrence and then into a loop',
      'I can recognise which dynamic programming family a problem belongs to',
      'I can say what a table costs in time and memory before I fill it',
    ],
  },
  {
    slug: 'numbers',
    code: 'contests',
    title: 'Numbers',
    summary:
      'The sieve, gcd and its extended form, arithmetic under a modulus, modular inverses, fast exponentiation, binomial coefficients mod a prime, and the Chinese remainder theorem.',
    buildsOn: ['basics', 'data-structures'],
    competencies: [
      'I can work under a modulus without overflowing',
      'I can find primes and factorise quickly',
      'I can count arrangements under a modulus',
    ],
  },
  {
    slug: 'strings',
    code: 'contests',
    title: 'Strings',
    summary:
      'Hashing a string and the collision risk that comes with it, KMP, the Z function, and suffix arrays: finding and comparing text faster than the obvious way, picking up where part 5 left off.',
    buildsOn: ['data-structures', 'memory'],
    competencies: [
      'I can match a pattern in linear time',
      'I can hash substrings and state the chance of a collision',
      'I can sort the suffixes of a string and use the result',
    ],
  },
  {
    slug: 'geometry',
    code: 'contests',
    title: 'Geometry',
    summary:
      'The cross product as the one primitive worth memorising, which side of a line a point is on, whether two segments cross, the convex hull, and a sweep across the plane.',
    buildsOn: ['basics', 'structure'],
    competencies: [
      'I can tell which side of a line a point falls on, exactly',
      'I can build the convex hull of a set of points',
      'I can avoid floating-point error by staying in integers',
    ],
  },
  {
    slug: 'greedy-and-games',
    code: 'contests',
    title: 'Greedy and games',
    summary:
      'When taking the best-looking option is provably right and when it quietly is not, exchange arguments, then impartial games: Nim, losing positions, and Grundy numbers.',
    buildsOn: ['basics', 'data-structures'],
    competencies: [
      'I can prove a greedy choice is safe with an exchange argument',
      'I can find the winning move in an impartial game',
    ],
  },
]

/** The sections whose units have steps in code/projects. */
export const beside = { projects, maths, ai, contests }

/** The parts, the projects and the stages of the sections beside the course: every group a lesson can belong to. */
export const units: Part[] = [...parts, ...projects, ...maths, ...ai, ...contests]

/** The section whose pages teach a unit (src/pages/<section>/<slug>/). */
export const sectionOf = (slug: string | undefined): 'guide' | keyof typeof beside =>
  (Object.keys(beside) as (keyof typeof beside)[]).find((key) => beside[key].some((unit) => unit.slug === slug)) ??
  'guide'
