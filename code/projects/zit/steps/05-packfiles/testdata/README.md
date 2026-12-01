`stages.git` is a repository made by git 2.53 (six commits, "Stage 1" to "Stage 6", each changing one line of
`route.txt`), then packed with `git gc --aggressive`: its objects are all in one packfile, some stored as deltas,
and its branch is in `packed-refs`. The tests read it with zit.
