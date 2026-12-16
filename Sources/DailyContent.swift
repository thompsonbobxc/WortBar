import Foundation

/// Word and phrase of the day. The lists are built in, so this works offline and
/// costs nothing; each day picks one word and one phrase, and the same day always
/// gives the same pair.
struct DailyWord {
    let article: String?     // der / die / das for nouns, nil otherwise
    let word: String
    let forms: String        // plural, verb forms, or comparison
    let kind: String         // Nomen, Verb, Adjektiv
    let english: String
    let example: String
    let exampleEnglish: String

    /// The text to look up in WortBar ("das Fernweh" → "Fernweh").
    /// "sich freuen (auf)" → "freuen".
    var lookupText: String {
        var w = word
        if let p = w.firstIndex(of: "(") { w = String(w[..<p]) }
        if w.hasPrefix("sich ") { w.removeFirst(5) }
        return w.trimmingCharacters(in: .whitespaces)
    }
}

struct DailyPhrase {
    let german: String
    let english: String
    let note: String
}

enum Daily {
    /// Days since a fixed point, so the pick changes at local midnight.
    static func dayNumber(_ date: Date = Date()) -> Int {
        let start = Calendar.current.startOfDay(for: date)
        return Int((start.timeIntervalSince1970 + Double(TimeZone.current.secondsFromGMT(for: start))) / 86_400)
    }

    static func todayKey(_ date: Date = Date()) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    /// Steps through each list with a prime stride, so words of the same kind
    /// don't come on consecutive days, and every entry is used before any repeats.
    static func word(for date: Date = Date()) -> DailyWord {
        words[pick(dayNumber(date), stride: 37, offset: 0, count: words.count)]
    }

    static func phrase(for date: Date = Date()) -> DailyPhrase {
        phrases[pick(dayNumber(date), stride: 41, offset: 7, count: phrases.count)]
    }

    private static func pick(_ day: Int, stride: Int, offset: Int, count: Int) -> Int {
        func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
        let s = gcd(stride, count) == 1 ? stride : 1   // must be coprime so nothing is skipped
        return ((day % count) * s + offset) % count
    }

    /// All words: the list below plus the B1/B2 data in DailyWords*.swift, without duplicates.
    static let words: [DailyWord] = {
        var seen = Set<String>()
        let parsed = [wordData1, wordData2, wordData3].flatMap(parseWords)
        return (baseWords + parsed).filter { seen.insert("\($0.kind)|\($0.word.lowercased())").inserted }
    }()

    /// All phrases: the list below plus DailyPhrases.swift, without duplicates.
    static let phrases: [DailyPhrase] = {
        var seen = Set<String>()
        let parsed: [DailyPhrase] = phraseData.split(separator: "\n").compactMap { line in
            let f = line.split(separator: "|", omittingEmptySubsequences: false).map { String($0).trimmingCharacters(in: .whitespaces) }
            guard f.count >= 2, !f[0].isEmpty else { return nil }
            return DailyPhrase(german: f[0], english: f[1], note: f.count > 2 ? f[2] : "")
        }
        return (basePhrases + parsed).filter { p in
            seen.insert(p.german.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".!?,… "))).inserted
        }
    }()

    private static let kinds = ["n": "Nomen", "v": "Verb", "a": "Adjektiv", "b": "Adverb", "k": "Konjunktion", "p": "Präposition"]

    private static func parseWords(_ data: String) -> [DailyWord] {
        data.split(separator: "\n").compactMap { line in
            let f = line.split(separator: "|", omittingEmptySubsequences: false).map { String($0).trimmingCharacters(in: .whitespaces) }
            guard f.count == 7, let kind = kinds[f[0]], !f[2].isEmpty else { return nil }
            let forms: String
            if f[0] == "n" { forms = f[3].isEmpty ? "usually no plural" : "pl. die \(f[3])" } else { forms = f[3] }
            return DailyWord(article: f[1].isEmpty ? nil : f[1], word: f[2], forms: forms, kind: kind,
                             english: f[4], example: f[5], exampleEnglish: f[6])
        }
    }

    private static func N(_ a: String, _ w: String, _ pl: String, _ en: String, _ ex: String, _ exEn: String) -> DailyWord {
        DailyWord(article: a, word: w, forms: pl.isEmpty ? "usually no plural" : "pl. die \(pl)", kind: "Nomen", english: en, example: ex, exampleEnglish: exEn)
    }
    private static func V(_ w: String, _ forms: String, _ en: String, _ ex: String, _ exEn: String) -> DailyWord {
        DailyWord(article: nil, word: w, forms: forms, kind: "Verb", english: en, example: ex, exampleEnglish: exEn)
    }
    private static func A(_ w: String, _ forms: String, _ en: String, _ ex: String, _ exEn: String) -> DailyWord {
        DailyWord(article: nil, word: w, forms: forms, kind: "Adjektiv", english: en, example: ex, exampleEnglish: exEn)
    }
    private static func P(_ de: String, _ en: String, _ note: String = "") -> DailyPhrase {
        DailyPhrase(german: de, english: en, note: note)
    }

    private static let baseWords: [DailyWord] = [
        N("das", "Fernweh", "", "wanderlust, longing for faraway places", "Im Winter packt mich immer das Fernweh.", "In winter I always get wanderlust."),
        N("die", "Gemütlichkeit", "", "cosiness, a warm and relaxed feeling", "Ich liebe die Gemütlichkeit eines Cafés im Winter.", "I love the cosiness of a café in winter."),
        N("der", "Feierabend", "Feierabende", "the end of the working day, time off after work", "Endlich Feierabend!", "Finally done with work!"),
        N("das", "Brötchen", "Brötchen", "bread roll", "Zum Frühstück esse ich gern ein Brötchen mit Käse.", "For breakfast I like to eat a roll with cheese."),
        N("die", "Sehenswürdigkeit", "Sehenswürdigkeiten", "sight, tourist attraction", "Das Brandenburger Tor ist eine berühmte Sehenswürdigkeit.", "The Brandenburg Gate is a famous sight."),
        N("der", "Schmetterling", "Schmetterlinge", "butterfly", "Im Garten fliegt ein bunter Schmetterling.", "A colourful butterfly is flying in the garden."),
        N("die", "Schadenfreude", "", "pleasure at someone else's misfortune", "Seine Schadenfreude war nicht zu übersehen.", "His glee at their misfortune was impossible to miss."),
        N("der", "Termin", "Termine", "appointment", "Ich habe morgen einen Termin beim Arzt.", "I have a doctor's appointment tomorrow."),
        N("die", "Erfahrung", "Erfahrungen", "experience", "Das war eine wichtige Erfahrung für mich.", "That was an important experience for me."),
        N("das", "Geschenk", "Geschenke", "present, gift", "Vielen Dank für das schöne Geschenk!", "Thank you very much for the lovely present!"),
        N("der", "Regenschirm", "Regenschirme", "umbrella", "Vergiss deinen Regenschirm nicht!", "Don't forget your umbrella!"),
        N("die", "Rechnung", "Rechnungen", "bill, invoice", "Können wir bitte die Rechnung haben?", "Could we have the bill, please?"),
        N("das", "Wochenende", "Wochenenden", "weekend", "Was machst du am Wochenende?", "What are you doing at the weekend?"),
        N("der", "Kühlschrank", "Kühlschränke", "fridge", "Die Milch steht im Kühlschrank.", "The milk is in the fridge."),
        N("die", "Gelegenheit", "Gelegenheiten", "opportunity, chance", "Das ist eine gute Gelegenheit, Deutsch zu üben.", "This is a good chance to practise German."),
        N("das", "Ergebnis", "Ergebnisse", "result", "Das Ergebnis war besser als erwartet.", "The result was better than expected."),
        N("der", "Zusammenhang", "Zusammenhänge", "connection, context", "In diesem Zusammenhang ist das sehr wichtig.", "In this context that is very important."),
        N("die", "Mannschaft", "Mannschaften", "team", "Unsere Mannschaft hat gestern gewonnen.", "Our team won yesterday."),
        N("das", "Gewitter", "Gewitter", "thunderstorm", "Heute Abend soll es ein Gewitter geben.", "There's supposed to be a thunderstorm this evening."),
        N("der", "Bahnhof", "Bahnhöfe", "train station", "Wir treffen uns um acht am Bahnhof.", "We're meeting at the station at eight."),
        N("die", "Einladung", "Einladungen", "invitation", "Danke für die Einladung zu deiner Party.", "Thanks for the invitation to your party."),
        N("das", "Verständnis", "", "understanding", "Vielen Dank für Ihr Verständnis.", "Thank you for your understanding."),
        N("der", "Wortschatz", "Wortschätze", "vocabulary", "Ich lese viel, um meinen Wortschatz zu erweitern.", "I read a lot to expand my vocabulary."),
        N("die", "Kneipe", "Kneipen", "pub, bar", "Nach der Arbeit gehen wir in die Kneipe.", "After work we go to the pub."),
        N("das", "Lieblingsessen", "Lieblingsessen", "favourite food", "Spätzle sind mein Lieblingsessen.", "Spätzle are my favourite food."),
        N("der", "Handschuh", "Handschuhe", "glove", "Ohne Handschuhe ist es draußen zu kalt.", "Without gloves it's too cold outside."),
        N("die", "Fahrkarte", "Fahrkarten", "ticket (for a train or bus)", "Hast du schon eine Fahrkarte gekauft?", "Have you already bought a ticket?"),
        N("das", "Gedächtnis", "Gedächtnisse", "memory (the ability to remember)", "Ich habe ein schlechtes Gedächtnis für Namen.", "I have a bad memory for names."),
        N("der", "Spaziergang", "Spaziergänge", "walk, stroll", "Nach dem Essen machen wir einen Spaziergang.", "After the meal we go for a walk."),
        N("die", "Ausrede", "Ausreden", "excuse", "Das ist doch nur eine Ausrede!", "That's just an excuse!"),
        N("das", "Abenteuer", "Abenteuer", "adventure", "Die Reise war ein echtes Abenteuer.", "The trip was a real adventure."),
        N("der", "Ohrwurm", "Ohrwürmer", "earworm, a tune stuck in your head", "Dieses Lied ist ein echter Ohrwurm.", "This song is a real earworm."),
        N("die", "Vorfreude", "", "the joy of looking forward to something", "Die Vorfreude ist die schönste Freude.", "Looking forward to something is the greatest joy."),
        N("das", "Heimweh", "", "homesickness", "Im ersten Monat hatte ich starkes Heimweh.", "In the first month I was very homesick."),
        N("der", "Kummerspeck", "", "weight gained from comfort eating (literally \"grief bacon\")", "Nach der Trennung hatte er ein bisschen Kummerspeck.", "After the break-up he had put on a bit of comfort-eating weight."),
        N("die", "Treppe", "Treppen", "stairs, staircase", "Der Aufzug ist kaputt, wir nehmen die Treppe.", "The lift is broken, we'll take the stairs."),
        N("das", "Ziel", "Ziele", "goal, destination", "Mein Ziel ist es, fließend Deutsch zu sprechen.", "My goal is to speak German fluently."),
        N("der", "Unterschied", "Unterschiede", "difference", "Ich sehe keinen Unterschied.", "I don't see any difference."),
        N("die", "Wohnung", "Wohnungen", "flat, apartment", "Wir suchen eine größere Wohnung.", "We're looking for a bigger flat."),
        N("das", "Werkzeug", "Werkzeuge", "tool", "Hast du das richtige Werkzeug dafür?", "Do you have the right tool for it?"),
        N("der", "Stau", "Staus", "traffic jam", "Ich stand eine Stunde im Stau.", "I was stuck in traffic for an hour."),
        N("die", "Geduld", "", "patience", "Beim Sprachenlernen braucht man Geduld.", "Learning languages takes patience."),
        N("das", "Pfand", "Pfänder", "deposit (on bottles and cans)", "Auf diese Flasche gibt es 25 Cent Pfand.", "There's a 25-cent deposit on this bottle."),
        N("der", "Gutschein", "Gutscheine", "voucher, gift card", "Ich habe einen Gutschein fürs Kino bekommen.", "I got a voucher for the cinema."),
        N("die", "Nachbarschaft", "Nachbarschaften", "neighbourhood", "In unserer Nachbarschaft gibt es eine tolle Bäckerei.", "There's a great bakery in our neighbourhood."),
        N("das", "Missverständnis", "Missverständnisse", "misunderstanding", "Das war wohl ein Missverständnis.", "That must have been a misunderstanding."),
        N("der", "Feiertag", "Feiertage", "public holiday", "Morgen ist ein Feiertag, die Geschäfte sind zu.", "Tomorrow is a public holiday, the shops are closed."),
        N("die", "Brille", "Brillen", "glasses, spectacles", "Ich finde meine Brille nicht.", "I can't find my glasses."),
        N("das", "Fahrrad", "Fahrräder", "bicycle", "Ich fahre jeden Tag mit dem Fahrrad zur Arbeit.", "I cycle to work every day."),
        N("der", "Augenblick", "Augenblicke", "moment", "Einen Augenblick, bitte!", "Just a moment, please!"),
        N("die", "Gänsehaut", "", "goosebumps", "Bei diesem Lied bekomme ich Gänsehaut.", "This song gives me goosebumps."),
        N("das", "Bedürfnis", "Bedürfnisse", "need", "Ich habe das Bedürfnis nach Ruhe.", "I feel the need for some peace and quiet."),
        N("der", "Eindruck", "Eindrücke", "impression", "Er hat einen guten Eindruck gemacht.", "He made a good impression."),
        N("die", "Sprache", "Sprachen", "language", "Deutsch ist eine schöne Sprache.", "German is a beautiful language."),
        N("der", "Löffel", "Löffel", "spoon", "Kann ich bitte einen Löffel haben?", "Could I have a spoon, please?"),

        V("sich freuen (auf)", "freute sich, hat sich gefreut", "to look forward to (with auf), to be happy", "Ich freue mich auf das Wochenende.", "I'm looking forward to the weekend."),
        V("vermissen", "vermisste, hat vermisst", "to miss (someone or something)", "Ich vermisse meine Familie.", "I miss my family."),
        V("erledigen", "erledigte, hat erledigt", "to take care of, to get done", "Ich muss heute noch ein paar Dinge erledigen.", "I still have to get a few things done today."),
        V("aufräumen", "räumte auf, hat aufgeräumt", "to tidy up", "Am Samstag räume ich meine Wohnung auf.", "On Saturday I'm tidying my flat."),
        V("sich verabreden", "verabredete sich, hat sich verabredet", "to arrange to meet", "Wir haben uns für Freitag verabredet.", "We've arranged to meet on Friday."),
        V("vergessen", "vergaß, hat vergessen", "to forget", "Ich habe meinen Schlüssel vergessen.", "I forgot my key."),
        V("empfehlen", "empfahl, hat empfohlen", "to recommend", "Kannst du mir ein gutes Buch empfehlen?", "Can you recommend a good book?"),
        V("sich beeilen", "beeilte sich, hat sich beeilt", "to hurry", "Beeil dich, der Zug fährt gleich ab!", "Hurry up, the train is about to leave!"),
        V("ausprobieren", "probierte aus, hat ausprobiert", "to try out", "Ich möchte das neue Restaurant ausprobieren.", "I'd like to try out the new restaurant."),
        V("vorschlagen", "schlug vor, hat vorgeschlagen", "to suggest", "Ich schlage vor, dass wir früher anfangen.", "I suggest we start earlier."),
        V("sich gewöhnen (an)", "gewöhnte sich, hat sich gewöhnt", "to get used to (with an)", "Ich habe mich an das Wetter gewöhnt.", "I've got used to the weather."),
        V("verschieben", "verschob, hat verschoben", "to postpone, to move", "Können wir das Treffen auf morgen verschieben?", "Can we move the meeting to tomorrow?"),
        V("umziehen", "zog um, ist umgezogen", "to move (house)", "Wir sind letztes Jahr nach Berlin umgezogen.", "We moved to Berlin last year."),
        V("sich entscheiden", "entschied sich, hat sich entschieden", "to decide", "Ich kann mich nicht entscheiden.", "I can't decide."),
        V("gelingen", "gelang, ist gelungen", "to succeed, to turn out well (es gelingt mir)", "Der Kuchen ist mir gut gelungen.", "My cake turned out well."),
        V("erwähnen", "erwähnte, hat erwähnt", "to mention", "Er hat das Problem gar nicht erwähnt.", "He didn't mention the problem at all."),
        V("schaffen", "schaffte, hat geschafft", "to manage, to get something done", "Wir haben es geschafft!", "We did it!"),
        V("sich erkälten", "erkältete sich, hat sich erkältet", "to catch a cold", "Zieh eine Jacke an, sonst erkältest du dich.", "Put a jacket on, or you'll catch a cold."),
        V("übernachten", "übernachtete, hat übernachtet", "to stay the night", "Wir übernachten in einer kleinen Pension.", "We're staying the night in a small guesthouse."),
        V("genießen", "genoss, hat genossen", "to enjoy", "Ich genieße die Ruhe am Sonntagmorgen.", "I enjoy the quiet on Sunday mornings."),
        V("verlieren", "verlor, hat verloren", "to lose", "Ich habe mein Handy verloren.", "I've lost my phone."),
        V("sich unterhalten", "unterhielt sich, hat sich unterhalten", "to chat, to have a conversation", "Wir haben uns lange unterhalten.", "We chatted for a long time."),
        V("abholen", "holte ab, hat abgeholt", "to pick up, to collect", "Ich hole dich um sieben am Bahnhof ab.", "I'll pick you up at the station at seven."),
        V("bestellen", "bestellte, hat bestellt", "to order", "Ich bestelle einen Kaffee.", "I'm ordering a coffee."),
        V("kündigen", "kündigte, hat gekündigt", "to quit (a job), to cancel (a contract)", "Sie hat ihren Job gekündigt.", "She quit her job."),

        A("gemütlich", "gemütlicher, am gemütlichsten", "cosy, comfortable, relaxed", "Das Café ist klein, aber sehr gemütlich.", "The café is small but very cosy."),
        A("pünktlich", "pünktlicher, am pünktlichsten", "punctual, on time", "Der Zug war heute ausnahmsweise pünktlich.", "For once the train was on time today."),
        A("anstrengend", "anstrengender, am anstrengendsten", "exhausting, strenuous", "Die Wanderung war ziemlich anstrengend.", "The hike was pretty exhausting."),
        A("lecker", "leckerer, am leckersten", "tasty, delicious", "Die Suppe ist wirklich lecker!", "The soup is really delicious!"),
        A("spannend", "spannender, am spannendsten", "exciting, gripping", "Der Film war total spannend.", "The film was really gripping."),
        A("ehrlich", "ehrlicher, am ehrlichsten", "honest", "Ehrlich gesagt habe ich keine Lust.", "To be honest, I don't feel like it."),
        A("müde", "müder, am müdesten", "tired", "Ich bin heute total müde.", "I'm really tired today."),
        A("umständlich", "umständlicher, am umständlichsten", "cumbersome, overly complicated", "Das Formular ist sehr umständlich.", "The form is very cumbersome."),
        A("zuverlässig", "zuverlässiger, am zuverlässigsten", "reliable", "Sie ist eine sehr zuverlässige Kollegin.", "She is a very reliable colleague."),
        A("vorsichtig", "vorsichtiger, am vorsichtigsten", "careful", "Sei vorsichtig, die Straße ist glatt.", "Be careful, the road is slippery."),
        A("neugierig", "neugieriger, am neugierigsten", "curious, nosy", "Kinder sind von Natur aus neugierig.", "Children are naturally curious."),
        A("peinlich", "peinlicher, am peinlichsten", "embarrassing", "Das war mir total peinlich.", "That was really embarrassing for me."),
        A("gründlich", "gründlicher, am gründlichsten", "thorough", "Lies den Vertrag gründlich durch.", "Read the contract through thoroughly."),
        A("gespannt", "gespannter, am gespanntesten", "eager to know, curious (gespannt sein)", "Ich bin gespannt, wie der Film endet.", "I can't wait to see how the film ends."),
        A("selbstverständlich", "no comparison", "of course, self-evident", "Das ist doch selbstverständlich!", "That goes without saying!"),
    ]

    private static let basePhrases: [DailyPhrase] = [
        P("Ich verstehe nur Bahnhof.", "It's all Greek to me.", "Literally \"I only understand train station.\""),
        P("Das ist nicht mein Bier.", "That's not my problem.", "Literally \"That's not my beer.\""),
        P("Hast du Tomaten auf den Augen?", "Are you blind? Can't you see it?", "Literally \"Do you have tomatoes on your eyes?\" Said when someone misses something obvious."),
        P("Da steppt der Bär.", "That's where the party is.", "Literally \"The bear is tap-dancing there.\" Used for a lively event."),
        P("Ich drücke dir die Daumen.", "I'll keep my fingers crossed for you.", "Literally \"I'm pressing my thumbs for you.\""),
        P("Jetzt geht's um die Wurst.", "It's now or never.", "Literally \"Now it's about the sausage.\""),
        P("Alles hat ein Ende, nur die Wurst hat zwei.", "All good things come to an end.", "Literally \"Everything has an end, only a sausage has two.\""),
        P("Ich habe die Nase voll.", "I'm fed up.", "Literally \"I have my nose full.\""),
        P("Das ist mir wurscht.", "I don't care either way.", "Colloquial; \"wurscht\" is a dialect form of Wurst (sausage)."),
        P("Da hast du Schwein gehabt!", "You were lucky there!", "\"Schwein haben\" (to have pig) means to be lucky."),
        P("Wie geht's dir?", "How are you?", "Informal. To be polite to a stranger, say \"Wie geht es Ihnen?\""),
        P("Mach's gut!", "Take care!", "A friendly, informal goodbye."),
        P("Schönen Feierabend!", "Have a nice evening!", "Said to colleagues when the working day ends."),
        P("Ich hätte gern einen Kaffee.", "I'd like a coffee, please.", "\"Ich hätte gern …\" is the polite way to order."),
        P("Können Sie das bitte wiederholen?", "Could you repeat that, please?", "Formal. Informal: \"Kannst du das bitte wiederholen?\""),
        P("Wie sagt man das auf Deutsch?", "How do you say that in German?"),
        P("Das kommt darauf an.", "That depends.", "Often shortened to \"Kommt drauf an.\""),
        P("Ich bin dabei!", "I'm in!", "Used to agree to join a plan."),
        P("Lass uns einen Kaffee trinken.", "Let's have a coffee.", "\"Lass uns …\" + infinitive means \"Let's …\"."),
        P("Was ist los?", "What's wrong? / What's going on?"),
        P("Keine Ahnung.", "No idea."),
        P("Na klar!", "Of course! / Sure!"),
        P("Gute Besserung!", "Get well soon!"),
        P("Prost! / Zum Wohl!", "Cheers!", "\"Prost\" is usual with beer, \"Zum Wohl\" with wine. Look people in the eye when you clink."),
        P("Guten Appetit!", "Enjoy your meal!", "Said before eating; the reply is \"Danke, gleichfalls!\" (Thanks, you too!)."),
        P("Das macht nichts.", "No problem. / It doesn't matter.", "A kind reply when someone apologises."),
        P("Auf jeden Fall!", "Definitely!"),
        P("Kein Wunder!", "No wonder!"),
        P("Ich habe keine Lust.", "I don't feel like it."),
        P("Morgenstund hat Gold im Mund.", "The early bird catches the worm.", "Literally \"The morning hour has gold in its mouth.\""),
        P("Übung macht den Meister.", "Practice makes perfect.", "Literally \"Practice makes the master.\""),
        P("Aller Anfang ist schwer.", "Every beginning is hard."),
        P("Wer rastet, der rostet.", "Use it or lose it.", "Literally \"Whoever rests, rusts.\""),
        P("Ende gut, alles gut.", "All's well that ends well."),
        P("Ohne Fleiß kein Preis.", "No pain, no gain.", "Literally \"Without diligence, no prize.\""),
        P("Lügen haben kurze Beine.", "Lies don't get you far.", "Literally \"Lies have short legs.\""),
        P("Kleider machen Leute.", "Clothes make the man.", "Literally \"Clothes make people.\""),
        P("Ich glaub, mein Schwein pfeift!", "I don't believe it!", "Literally \"I think my pig is whistling!\" A joking way to show surprise."),
        P("Ich habe einen Kater.", "I have a hangover.", "\"Kater\" also means tomcat."),
        P("die Katze im Sack kaufen", "to buy a pig in a poke", "To buy something without looking at it first. Literally \"to buy the cat in the bag\"."),
        P("ins Fettnäpfchen treten", "to put your foot in it", "To make a social blunder. Literally \"to step into the little pot of grease\"."),
        P("auf dem Holzweg sein", "to be on the wrong track", "Literally \"to be on the timber path\"."),
        P("um den heißen Brei herumreden", "to beat around the bush", "Literally \"to talk around the hot porridge\"."),
        P("den Nagel auf den Kopf treffen", "to hit the nail on the head"),
        P("zwei Fliegen mit einer Klappe schlagen", "to kill two birds with one stone", "Literally \"to swat two flies with one swatter\"."),
        P("jemandem einen Bären aufbinden", "to pull someone's leg", "To tell someone a tall tale. Literally \"to tie a bear onto someone\"."),
        P("Das ist nur ein Katzensprung.", "It's just a stone's throw away.", "Literally \"It's only a cat's jump.\""),
        P("Ich bin fix und fertig.", "I'm completely worn out."),
        P("Das ist Schnee von gestern.", "That's old news.", "Literally \"That's yesterday's snow.\""),
        P("Alles in Butter.", "Everything's fine.", "Literally \"Everything in butter.\""),
        P("Können wir unter vier Augen sprechen?", "Can we talk in private?", "\"unter vier Augen\" literally means \"under four eyes\"."),
        P("auf Wolke sieben schweben", "to be on cloud nine", "Literally \"to float on cloud seven\"."),
        P("Das Leben ist kein Ponyhof.", "Life isn't a bed of roses.", "Literally \"Life is not a pony farm.\""),
        P("nicht alle Tassen im Schrank haben", "to have a screw loose", "Literally \"not to have all the cups in the cupboard\"."),
        P("sich zum Affen machen", "to make a fool of yourself", "Literally \"to make yourself into a monkey\"."),
        P("mit dem linken Fuß aufstehen", "to get out of bed on the wrong side", "Literally \"to get up with the left foot\"."),
        P("Ich bin ganz Ohr.", "I'm all ears."),
        P("Es ist höchste Zeit.", "It's high time."),
        P("Es liegt mir auf der Zunge.", "It's on the tip of my tongue."),
        P("Wie bitte?", "Pardon? / Sorry, what did you say?"),
        P("Ich freue mich darauf.", "I'm looking forward to it."),
        P("Ich bin mir nicht sicher.", "I'm not sure."),
        P("Was meinst du damit?", "What do you mean by that?"),
        P("Stimmt so.", "Keep the change.", "Said when paying, to leave the rest as a tip."),
        P("Zusammen oder getrennt?", "Together or separately?", "What the waiter asks when you pay: one bill or separate bills?"),
        P("Ist hier noch frei?", "Is this seat free?"),
        P("Ich lerne seit einem Jahr Deutsch.", "I've been learning German for a year.", "With \"seit\", German uses the present tense for something still going on."),
        P("Was machst du beruflich?", "What do you do for a living?"),
        P("Hast du Lust, ins Kino zu gehen?", "Do you feel like going to the cinema?", "\"Lust haben\" means to feel like doing something."),
        P("Das geht leider nicht.", "Unfortunately that won't work."),
        P("Sag Bescheid!", "Let me know!"),
        P("Ich melde mich.", "I'll be in touch."),
        P("Alles Gute zum Geburtstag!", "Happy birthday!"),
        P("Ich habe mich verlaufen.", "I'm lost.", "On foot. If you're driving, say \"Ich habe mich verfahren.\""),
        P("Hals- und Beinbruch!", "Break a leg!", "Literally \"Neck and leg break!\" Said to wish luck."),
        P("Mir ist kalt.", "I'm cold.", "Not \"Ich bin kalt\", which means you're a cold person."),
        P("Mir ist langweilig.", "I'm bored.", "Not \"Ich bin langweilig\", which means \"I'm boring\"."),
        P("Das ist ja der Hammer!", "That's amazing! / That's outrageous!", "Literally \"That's the hammer!\" Works for good and bad surprises."),
        P("Butter bei die Fische!", "Get to the point!", "Northern German, deliberately ungrammatical. Literally \"Butter with the fish!\""),
        P("klar wie Kloßbrühe", "crystal clear", "Literally \"clear as dumpling broth\"."),
        P("Da liegt der Hund begraben.", "That's the heart of the matter.", "Literally \"That's where the dog is buried.\""),
        P("Wo drückt der Schuh?", "What's bothering you?", "Literally \"Where does the shoe pinch?\""),
        P("Gut Ding will Weile haben.", "Good things take time."),
        P("Das ist mir Wurst.", "I couldn't care less.", "Literally \"That's sausage to me.\""),
        P("Es tut mir leid.", "I'm sorry."),
        P("Bis bald!", "See you soon!"),
        P("Darf ich Sie etwas fragen?", "May I ask you something?", "Formal \"Sie\". Informal: \"Darf ich dich etwas fragen?\""),
        P("Einen Moment, bitte.", "One moment, please."),
        P("Ich hab's eilig.", "I'm in a hurry."),
        P("Das stimmt.", "That's right."),
        P("Ich glaube schon.", "I think so."),
    ]
}
