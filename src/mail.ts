// 60 short mails to a cycling club, and a filter that counts their words (as in ai's mail.zig and bayes.zig).

const ok = `the ride on sunday starts at nine at the bridge
can you bring a spare tube on saturday
training is moved to thursday because of the rain
thanks for the lift to the race
who has a pump that fits my old bike
the coach wants the times from last week
we meet at the shop and ride to the lake
your new wheel is ready at the shop
please pay the club fee before the end of march
here are the photos from the race on sunday
i am ill and can not ride this week
the road over the hill is closed on saturday
anna won the sprint and tom was third
do you have time for a short ride tonight
the bus to the race leaves at six
my chain broke can you help me fix it
next week we train on the track
the winner gets a free coffee at the shop
please send me your times for the list
we need two more riders for the team
lunch after the ride is at the lake
the new shirts are here come and get yours
is the track open on monday
i found your helmet on the bus
the race is moved to june because of the snow
good luck for the climb tomorrow
can we meet at eight to fix the wheel
the coach is ill so there is no training tonight
tom has a spare helmet for your sister
the map for the long ride is on the table
please bring your own water on sunday
the team photo is on friday before training
how was the climb in the rain
the shop is closed next week
we ride slowly so new riders can come
your bike is ready and the bill is small`.split('\n')

const spam = `you have won a free bike click here now
click here to get your prize today
win money fast with this secret trick
your account is closed click to open it now
free money for you no work needed
get cheap watches now only today
you are our lucky winner claim your prize
lose weight fast with this free trick
last chance to claim your money now
cheap tickets click here before they are gone
make money at home with no work
this secret trick makes you rich fast
your prize is ready click here to claim
free phone for the first hundred click now
only today cheap phones for you
you have won money claim it before friday
click here and win a trip to the sea
rich people use this secret get it free
your bank needs you to click here now
best price for cheap pills order today
claim your free trip now last chance
order now and get two for one today
win a new phone click and pay nothing
get rich at home click here for the secret`.split('\n')

export const mails = [...ok.map((text) => ({ text, spam: false })), ...spam.map((text) => ({ text, spam: true }))]

/** How much a word speaks for spam (above 0) or against it, from two of each three mails. A word never seen says nothing. */
export function weights(): (word: string) => number {
  const counts = [new Map<string, number>(), new Map<string, number>()]
  const totals = [0, 0]
  const known = new Set<string>()
  for (const [i, mail] of mails.entries()) {
    if (i % 3 === 2) continue
    for (const word of mail.text.split(' ')) {
      const side = mail.spam ? 1 : 0
      counts[side]!.set(word, (counts[side]!.get(word) ?? 0) + 1)
      totals[side]!++
      known.add(word)
    }
  }
  const share = (side: number, word: string) => ((counts[side]!.get(word) ?? 0) + 1) / (totals[side]! + known.size)
  return (word) => (known.has(word) ? Math.log(share(1, word) / share(0, word)) : 0)
}
