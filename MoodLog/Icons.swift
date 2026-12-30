import Foundation

/// A symbol to pick for an activity or an important day.
nonisolated struct Icon: Hashable, Sendable {
    let symbol, name: String        // an SF Symbol, and what it's called here
    let words: [String]             // to find it by: its name, its group and more
}

/// The symbols in their groups, then the alphabet. All of them are in iOS 17.
nonisolated let iconGroups: [(name: String, icons: [Icon])] = library.components(separatedBy: "# ").dropFirst().map { group in
    let lines = group.split(separator: "\n").map(String.init), name = lines[0]
    return (name, lines.dropFirst().map { line in
        let parts = line.components(separatedBy: ": ")
        return Icon(symbol: parts[0], name: parts[1].components(separatedBy: ", ")[0], words: words(parts[1]) + words(name).filter { $0 != "and" })
    })
} + [("Letters", "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map { Icon(symbol: $0.lowercased() + ".circle", name: String($0), words: [$0.lowercased(), "letters", "alphabet"]) })]

/// The icons with a word that starts like each word typed. Those with exactly that word come first.
nonisolated func searchIcons(_ text: String) -> [Icon] {
    let typed = words(text)
    if typed.isEmpty { return [] }
    let found = iconGroups.flatMap(\.icons).filter { i in typed.allSatisfy { t in i.words.contains { $0.hasPrefix(t) } } }
    let exact = found.filter { i in typed.allSatisfy(i.words.contains) }
    return exact + found.filter { !exact.contains($0) }
}

nonisolated private func words(_ text: String) -> [String] {
    text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).split { !$0.isLetter && !$0.isNumber }.map(String.init)
}

nonisolated private let library = """
# Sleep
moon.stars: Night, slept well, moon, stars, evening, dreams
moon: Moon, slept okay, night
moon.zzz: Sleepy, slept badly, insomnia, tired, snoring, zzz, moon
bed.double: Bed, nap, rest, bedroom, hotel
alarm: Alarm, woke up, wake up, morning, early, clock
# People
person: Person, time alone, me, myself, solo, single
person.2: Two people, friends, couple, date, meeting
person.3: Group, friends, team, crowd, club, meeting, party
figure.2.and.child.holdinghands: Family, kids, children, parents, mom, dad
stroller: Stroller, baby, kids, children
teddybear: Teddy bear, toys, baby, kids, children, play, cuddle
heart: Heart, love, partner, relationship, date, girlfriend, boyfriend, wife, husband
heart.slash: Broken heart, breakup, argument, fight, lonely
bubble.left.and.bubble.right: Chat, talk, talking, conversation, messages, texting, therapy
phone: Phone call, telephone
envelope: Mail, email, letter, post, message
hand.wave: Wave, hello, hi, goodbye, bye
# Celebrations
gift: Gift, present, birthday, christmas
party.popper: Party, celebration, new year
birthday.cake: Cake, birthday, dessert, sweets, baking
balloon.2: Balloons, birthday, party
# Health
pills: Pills, medicine, medication, vitamins, supplements, drugs
cross.case: First aid, medicine, doctor, hospital, emergency
stethoscope: Doctor, checkup, appointment, hospital
facemask: Mask, unwell, sick, ill, cold, flu, covid
bandage: Bandage, injury, injured, hurt, pain, wound
brain.head.profile: Mind, brain, mental health, therapy, stress, anxiety, headache, migraine, thinking
figure.mind.and.body: Meditation, meditate, mindfulness, breathing, calm, relax, stretching
lungs: Lungs, breathing, asthma, cough
drop: Drop, period, blood, water, hydration
allergens: Allergies, allergy, hay fever, pollen
scalemass: Weight, weigh in, scale, diet
# Sports and exercise
figure.walk: Walk, walking, steps, stroll
figure.run: Run, running, jogging
figure.hiking: Hike, hiking, trail, mountains
figure.outdoor.cycle: Cycling, bike, biking, ride
bicycle: Bike, bicycle, cycling, biking, ride
figure.pool.swim: Swim, swimming, pool
figure.yoga: Yoga, stretching, pilates
figure.dance: Dance, dancing, zumba
figure.strengthtraining.traditional: Strength training, gym, weights, lifting, workout, fitness
dumbbell: Dumbbell, gym, weights, lifting, workout, fitness, training
soccerball: Soccer, football, ball
basketball: Basketball, ball
football: Football, american football, rugby, ball
tennis.racket: Tennis, racket, badminton, padel, squash
# Food and drink
fork.knife: Meal, eating, ate, breakfast, lunch, dinner, restaurant
frying.pan: Cooking, cook, kitchen, recipe, frying pan
carrot: Carrot, vegetables, ate well, healthy, vegetarian, vegan
takeoutbag.and.cup.and.straw: Fast food, takeout, takeaway, burger, junk food, soda
popcorn: Popcorn, snacks, sweets, movie, cinema
cup.and.saucer: Coffee, tea, cafe, caffeine
mug: Mug, beer, tea, coffee, hot chocolate
wineglass: Wine, alcohol, drinks, drinking, bar
waterbottle: Water, bottle, hydration
# Free time
book: Book, reading, novel
books.vertical: Books, reading, library
newspaper: Newspaper, news, reading, magazine
music.note: Music, song, listening, singing
guitars: Guitar, music, band, concert, practice
pianokeys: Piano, keyboard, music, practice
headphones: Headphones, music, podcast, audiobook, listening
tv: TV, television, series, shows, streaming
film: Movie, film, cinema, video
theatermasks: Theater, theatre, drama, acting, comedy
ticket: Ticket, event, concert, show, museum, cinema
gamecontroller: Video games, gaming, playing, console
dice: Board games, dice, playing, gambling
puzzlepiece: Puzzle, jigsaw, games, playing
paintpalette: Art, painting, creative, drawing, colors
paintbrush: Paintbrush, painting, art, decorating
pencil.and.scribble: Drawing, writing, sketching, journal, diary
scissors: Scissors, crafts, sewing, haircut, hairdresser
camera: Camera, photos, photography, pictures
# Home
house: Home, house, family, stayed in
sofa: Sofa, couch, rest, relax, lazy, living room
bubbles.and.sparkles: Cleaning, chores, tidying, housework
washer: Laundry, washing machine, clothes, chores
shower: Shower, bath, washing, hygiene, self care
hands.and.sparkles: Clean hands, washing, hygiene
hammer: Hammer, diy, building, repair, fix
wrench.and.screwdriver: Tools, diy, repair, fix, maintenance
lock: Lock, secret, private, security, key
# Work and school
briefcase: Work, job, office, business
laptopcomputer: Laptop, computer, coding, remote work
desktopcomputer: Computer, desktop, pc, coding, office
iphone: Phone, screen time, social media, scrolling, mobile
wifi.slash: Offline, wifi, internet, screen free, detox
graduationcap: Study, studying, university, college, graduation, exam, class, learning
backpack: Backpack, class, bag, trip
calendar: Calendar, plans, appointment, schedule, deadline, meeting
checklist: To-do list, todo, checklist, tasks, plans, productive
lightbulb: Idea, light, creative, inspiration, electricity
# Shopping and money
cart: Groceries, shopping, supermarket, store
bag: Shopping bag, clothes, store, mall
creditcard: Credit card, payment, spending, bills
banknote: Cash, money, salary, payday
dollarsign.circle: Money, dollar, savings, budget, finances
# Travel and places
car: Car, driving, drive, road trip, commute, traffic
bus: Bus, commute, public transport
tram: Train, tram, metro, subway, commute, public transport
airplane: Flight, plane, airplane, flying, vacation, holiday, airport
suitcase: Suitcase, luggage, packing, trip, vacation, holiday
fuelpump: Gas station, fuel, petrol
map: Map, trip, exploring, sightseeing
globe: World, globe, earth, language, abroad
building.2: City, buildings, office, town, apartment
building.columns: Museum, bank, university, government
beach.umbrella: Beach, sea, summer, vacation, holiday
tent: Camping, tent, outdoors
# Nature and weather
tree: Tree, outdoors, park, forest, garden
leaf: Leaf, plants, garden, ate well, healthy, salad
mountain.2: Mountains, outdoors, hiking, climbing
flame: Fire, flame, campfire, barbecue, hot, streak
sun.max: Sun, sunny, summer, hot, day
cloud: Cloud, cloudy
smoke: Smoke, smoking, cigarettes, vaping, fog
cloud.rain: Rain, rainy, wet
cloud.snow: Snow, snowing, winter
snowflake: Snowflake, snow, winter, cold, freezing, skiing
cloud.bolt: Storm, thunder, lightning
wind: Wind, windy
thermometer.sun: Heat, hot, temperature, fever, summer
umbrella: Umbrella, rain
# Animals
pawprint: Paw, pets, vet
dog: Dog, puppy, pets
cat: Cat, kitten, pets
fish: Fish, fishing, seafood, pets
ladybug: Ladybug, bugs, insects
# Symbols
star: Star, favorite, special
sparkles: Sparkles, magic, special, beauty, skincare
trophy: Trophy, win, won, success, achievement
medal: Medal, win, won, success, achievement, race
flag: Flag, goal, finish, milestone
hands.clap: Applause, clapping, praise, proud
hand.thumbsup: Thumbs up, good, yes, like
hand.thumbsdown: Thumbs down, bad, no, dislike
face.smiling: Smile, happy, face, laughing
exclamationmark.triangle: Warning, problem, trouble, danger, important
bolt: Bolt, energy, power, electricity, lightning
hourglass: Hourglass, waiting, time, late
bell: Bell, reminder, notification
tag: Tag, label, sale, price
circle: Circle, other
"""
