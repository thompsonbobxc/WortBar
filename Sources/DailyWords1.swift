// Word of the day data, mostly B1/B2 level. One entry per line:
// kind|article|word|forms|English|example|example in English
// kind: n = noun, v = verb, a = adjective, b = adverb, k = conjunction, p = preposition
// forms: plural for nouns (empty = no plural), Präteritum + Perfekt for verbs,
// comparative + superlative for adjectives (empty = not compared).

extension Daily {
    static let wordData1 = #"""
n|die|Absicht|Absichten|intention|Das war keine böse Absicht.|I didn't mean any harm.
n|die|Abteilung|Abteilungen|department|Sie arbeitet in der Marketingabteilung.|She works in the marketing department.
n|die|Ahnung|Ahnungen|idea, notion, hunch|Hast du eine Ahnung, wo mein Schlüssel ist?|Do you have any idea where my key is?
n|der|Alltag||everyday life, daily routine|Im Alltag spreche ich fast nur Deutsch.|In everyday life I speak almost only German.
n|die|Anforderung|Anforderungen|requirement, demand|Die Anforderungen in diesem Job sind hoch.|The demands of this job are high.
n|das|Angebot|Angebote|offer|Das Angebot gilt nur bis Freitag.|The offer is only valid until Friday.
n|der|Anlass|Anlässe|occasion, reason|Zu welchem Anlass trägst du den Anzug?|What's the occasion for the suit?
n|die|Anmeldung|Anmeldungen|registration|Die Anmeldung für den Kurs ist online möglich.|You can register for the course online.
n|die|Ansicht|Ansichten|view, opinion|Meiner Ansicht nach hat er recht.|In my view he's right.
n|der|Anspruch|Ansprüche|claim, entitlement; standard|Sie hat Anspruch auf 30 Tage Urlaub.|She's entitled to 30 days' holiday.
n|die|Anstrengung|Anstrengungen|effort, exertion|Mit etwas Anstrengung schaffst du das.|With a bit of effort you'll manage it.
n|der|Antrag|Anträge|application (form)|Ich habe einen Antrag auf ein Visum gestellt.|I've applied for a visa.
n|die|Anzeige|Anzeigen|advertisement; report to the police|Ich habe die Wohnung über eine Anzeige gefunden.|I found the flat through an ad.
n|der|Ärger||trouble, annoyance|Mach keinen Ärger!|Don't cause trouble!
n|die|Aufgabe|Aufgaben|task, assignment|Das ist keine leichte Aufgabe.|That's not an easy task.
n|die|Aufmerksamkeit|Aufmerksamkeiten|attention|Vielen Dank für Ihre Aufmerksamkeit.|Thank you for your attention.
n|der|Aufwand||effort, expense|Der Aufwand hat sich gelohnt.|The effort was worth it.
n|die|Ausbildung|Ausbildungen|vocational training, apprenticeship|Sie macht eine Ausbildung zur Krankenpflegerin.|She's training to be a nurse.
n|der|Ausflug|Ausflüge|outing, day trip|Am Sonntag machen wir einen Ausflug an den See.|On Sunday we're taking a trip to the lake.
n|die|Auswahl|Auswahlen|selection, choice|Das Restaurant hat eine große Auswahl an Weinen.|The restaurant has a large selection of wines.
n|die|Bedeutung|Bedeutungen|meaning, significance|Was ist die Bedeutung dieses Wortes?|What's the meaning of this word?
n|die|Bedingung|Bedingungen|condition|Ich helfe dir unter einer Bedingung.|I'll help you on one condition.
n|der|Beitrag|Beiträge|contribution; fee; post|Jeder leistet einen Beitrag.|Everyone makes a contribution.
n|die|Belastung|Belastungen|burden, strain|Der Stress ist eine große Belastung.|The stress is a heavy burden.
n|die|Beratung|Beratungen|advice, consultation|Die Beratung ist kostenlos.|The consultation is free.
n|der|Bereich|Bereiche|area, field|In welchem Bereich arbeitest du?|What field do you work in?
n|der|Bericht|Berichte|report|Ich muss bis morgen den Bericht schreiben.|I have to write the report by tomorrow.
n|der|Beruf|Berufe|profession, occupation|Was bist du von Beruf?|What do you do for a living?
n|die|Beschwerde|Beschwerden|complaint; (pl.) aches, symptoms|Ich möchte mich beschweren – wo kann ich eine Beschwerde einreichen?|I'd like to complain – where can I file a complaint?
n|der|Besitz||possession, property|Das Haus ist seit 100 Jahren im Besitz der Familie.|The house has been owned by the family for 100 years.
n|die|Bestätigung|Bestätigungen|confirmation|Sie bekommen eine Bestätigung per E-Mail.|You'll receive a confirmation by email.
n|der|Betrag|Beträge|amount (of money)|Bitte überweisen Sie den Betrag bis Ende des Monats.|Please transfer the amount by the end of the month.
n|der|Betrieb|Betriebe|company, business; operation|Die Maschine ist außer Betrieb.|The machine is out of order.
n|die|Bewerbung|Bewerbungen|job application|Ich habe schon zehn Bewerbungen geschrieben.|I've already written ten applications.
n|die|Bewegung|Bewegungen|movement; exercise|Du brauchst mehr Bewegung.|You need more exercise.
n|die|Beziehung|Beziehungen|relationship|Sie sind seit drei Jahren in einer Beziehung.|They've been in a relationship for three years.
n|die|Bildung||education|Bildung ist der Schlüssel zum Erfolg.|Education is the key to success.
n|der|Blick|Blicke|look, glance; view|Von hier hat man einen tollen Blick auf die Stadt.|From here you have a great view of the city.
n|der|Datenschutz||data protection, privacy|Datenschutz wird in Deutschland sehr ernst genommen.|Data protection is taken very seriously in Germany.
n|die|Dauer||duration|Für die Dauer des Kurses wohne ich bei Freunden.|For the duration of the course I'm staying with friends.
n|die|Ehrlichkeit||honesty|Ich schätze deine Ehrlichkeit.|I appreciate your honesty.
n|die|Einrichtung|Einrichtungen|furnishings; institution|Die Einrichtung der Wohnung ist sehr modern.|The flat is furnished in a very modern style.
n|die|Einstellung|Einstellungen|attitude; setting|Mit dieser Einstellung kommst du weit.|With that attitude you'll go far.
n|die|Entfernung|Entfernungen|distance|Die Entfernung bis zur Stadt beträgt zehn Kilometer.|The distance to the town is ten kilometres.
n|die|Entscheidung|Entscheidungen|decision|Das war die richtige Entscheidung.|That was the right decision.
n|die|Entwicklung|Entwicklungen|development|Die Entwicklung der Stadt ist beeindruckend.|The city's development is impressive.
n|das|Ereignis|Ereignisse|event|Die Hochzeit war ein großes Ereignis.|The wedding was a big event.
n|der|Erfolg|Erfolge|success|Viel Erfolg bei der Prüfung!|Good luck in the exam!
n|die|Erholung||rest, recovery, relaxation|Ich brauche dringend Erholung.|I badly need a rest.
n|die|Erinnerung|Erinnerungen|memory; reminder|Ich habe schöne Erinnerungen an meine Kindheit.|I have lovely memories of my childhood.
n|die|Erlaubnis|Erlaubnisse|permission, permit|Du brauchst eine Erlaubnis, um hier zu parken.|You need a permit to park here.
n|die|Ernährung||diet, nutrition|Eine gesunde Ernährung ist wichtig.|A healthy diet is important.
n|die|Erwartung|Erwartungen|expectation|Der Film hat meine Erwartungen übertroffen.|The film exceeded my expectations.
n|die|Erziehung||upbringing|Die Erziehung der Kinder ist nicht einfach.|Bringing up children isn't easy.
n|die|Fähigkeit|Fähigkeiten|ability, skill|Sie hat die Fähigkeit, gut zuzuhören.|She has the ability to listen well.
n|der|Fall|Fälle|case; fall|Auf jeden Fall komme ich mit.|I'm definitely coming along.
n|die|Folge|Folgen|consequence; episode|Das hat Folgen!|That will have consequences!
n|die|Forderung|Forderungen|demand|Die Gewerkschaft stellt hohe Forderungen.|The union is making big demands.
n|der|Fortschritt|Fortschritte|progress|Du machst gute Fortschritte im Deutschen.|You're making good progress in German.
n|die|Freiheit|Freiheiten|freedom|Die Freiheit ist ein hohes Gut.|Freedom is a precious thing.
n|die|Freizeit||free time|Was machst du in deiner Freizeit?|What do you do in your free time?
n|der|Frieden||peace|Lass mich in Frieden!|Leave me in peace!
n|die|Gebühr|Gebühren|fee, charge|Für die Karte fällt eine Gebühr an.|There's a fee for the card.
n|das|Gefühl|Gefühle|feeling|Ich habe ein gutes Gefühl.|I have a good feeling.
n|die|Gegend|Gegenden|area, region|Wohnst du hier in der Gegend?|Do you live around here?
n|der|Gegensatz|Gegensätze|contrast, opposite|Im Gegensatz zu dir mag ich Regen.|Unlike you, I like rain.
n|das|Gehalt|Gehälter|salary|Das Gehalt kommt am Monatsende.|The salary is paid at the end of the month.
n|das|Geheimnis|Geheimnisse|secret|Kannst du ein Geheimnis bewahren?|Can you keep a secret?
n|die|Gesellschaft|Gesellschaften|society; company|Wir leben in einer offenen Gesellschaft.|We live in an open society.
n|das|Gesetz|Gesetze|law|Das neue Gesetz tritt im Januar in Kraft.|The new law comes into force in January.
n|die|Gesundheit||health|Gesundheit ist das Wichtigste.|Health is the most important thing.
n|die|Gewohnheit|Gewohnheiten|habit|Das ist eine schlechte Gewohnheit.|That's a bad habit.
n|der|Grund|Gründe|reason; ground|Aus welchem Grund hast du abgesagt?|Why did you cancel?
n|die|Grundlage|Grundlagen|basis, foundation|Grammatik ist die Grundlage der Sprache.|Grammar is the foundation of a language.
n|die|Haltung|Haltungen|attitude; posture|Achte auf eine gerade Haltung!|Mind your posture!
n|die|Handlung|Handlungen|plot; action|Die Handlung des Romans ist spannend.|The novel's plot is gripping.
n|die|Herausforderung|Herausforderungen|challenge|Der neue Job ist eine echte Herausforderung.|The new job is a real challenge.
n|die|Herkunft|Herkünfte|origin, background|Die Herkunft spielt keine Rolle.|Where you come from doesn't matter.
n|die|Hilfe|Hilfen|help|Danke für deine Hilfe!|Thanks for your help!
n|der|Hinweis|Hinweise|hint, tip; notice|Danke für den Hinweis!|Thanks for the tip!
n|der|Inhalt|Inhalte|content(s)|Der Inhalt des Pakets war beschädigt.|The contents of the parcel were damaged.
n|die|Kenntnis|Kenntnisse|knowledge (usually plural)|Sie hat sehr gute Deutschkenntnisse.|She has a very good knowledge of German.
n|die|Kleinigkeit|Kleinigkeiten|little thing, trifle|Ich habe dir eine Kleinigkeit mitgebracht.|I've brought you a little something.
n|die|Konkurrenz|Konkurrenzen|competition, rivals|Die Konkurrenz schläft nicht.|The competition never sleeps.
n|der|Kontakt|Kontakte|contact|Lass uns in Kontakt bleiben!|Let's stay in touch!
n|die|Kraft|Kräfte|strength, power|Ich habe keine Kraft mehr.|I've got no strength left.
n|der|Kunde|Kunden|customer|Der Kunde ist König.|The customer is king.
n|die|Kündigung|Kündigungen|notice (of termination)|Er hat gestern seine Kündigung bekommen.|He was given notice yesterday.
n|die|Lage|Lagen|situation; location|Die Wohnung hat eine gute Lage.|The flat is in a good location.
n|der|Lärm||noise|Bei dem Lärm kann ich nicht schlafen.|I can't sleep with this noise.
n|die|Laune|Launen|mood|Du hast heute aber gute Laune!|You're in a good mood today!
n|die|Leistung|Leistungen|performance, achievement|Das war eine tolle Leistung!|That was a great achievement!
n|die|Lösung|Lösungen|solution|Wir finden bestimmt eine Lösung.|I'm sure we'll find a solution.
n|die|Lust||desire, wish to do something|Ich habe Lust auf Pizza.|I feel like pizza.
n|die|Mehrheit|Mehrheiten|majority|Die Mehrheit war dafür.|The majority was in favour.
n|die|Meinung|Meinungen|opinion|Was ist deine Meinung dazu?|What's your opinion on that?
n|die|Menge|Mengen|amount; crowd|Das kostet eine Menge Geld.|That costs a lot of money.
n|die|Miete|Mieten|rent|Die Mieten sind stark gestiegen.|Rents have risen sharply.
n|die|Möglichkeit|Möglichkeiten|possibility|Gibt es eine Möglichkeit, den Termin zu verschieben?|Is there any way to move the appointment?
n|der|Mut||courage|Dazu braucht man viel Mut.|That takes a lot of courage.
n|die|Nachricht|Nachrichten|message; (pl.) the news|Hast du meine Nachricht bekommen?|Did you get my message?
n|der|Nachteil|Nachteile|disadvantage|Jede Sache hat Vor- und Nachteile.|Everything has its pros and cons.
n|die|Neuigkeit|Neuigkeiten|piece of news|Gibt es Neuigkeiten?|Is there any news?
n|der|Notfall|Notfälle|emergency|Im Notfall rufen Sie die 112 an.|In an emergency, call 112.
n|die|Öffentlichkeit||the public|Der Plan wurde der Öffentlichkeit vorgestellt.|The plan was presented to the public.
n|die|Ordnung|Ordnungen|order, tidiness|Ist alles in Ordnung?|Is everything all right?
n|die|Pflicht|Pflichten|duty, obligation|Es ist deine Pflicht, pünktlich zu sein.|It's your duty to be on time.
n|die|Prüfung|Prüfungen|exam, test|Ich habe die B1-Prüfung bestanden!|I passed the B1 exam!
n|die|Rücksicht|Rücksichten|consideration|Nimm bitte Rücksicht auf die Nachbarn.|Please be considerate of the neighbours.
n|der|Ruf|Rufe|reputation; call|Das Restaurant hat einen guten Ruf.|The restaurant has a good reputation.
n|die|Ruhe||peace, quiet, calm|Ich brauche jetzt etwas Ruhe.|I need a bit of peace and quiet now.
n|der|Schaden|Schäden|damage|Der Sturm hat großen Schaden angerichtet.|The storm caused a lot of damage.
n|der|Schluss|Schlüsse|end, conclusion|Zum Schluss möchte ich mich bedanken.|Finally, I'd like to say thank you.
n|die|Schuld|Schulden|blame, fault; (pl.) debts|Das ist nicht deine Schuld.|That's not your fault.
n|die|Schwierigkeit|Schwierigkeiten|difficulty|Hast du Schwierigkeiten mit der Grammatik?|Are you having trouble with the grammar?
n|die|Sicherheit|Sicherheiten|safety, security; certainty|Sicherheit geht vor.|Safety first.
n|die|Sorge|Sorgen|worry|Mach dir keine Sorgen!|Don't worry!
n|die|Stimmung|Stimmungen|mood, atmosphere|Die Stimmung auf der Party war super.|The atmosphere at the party was great.
n|die|Strafe|Strafen|punishment; fine|Für Falschparken gibt es eine Strafe.|You get a fine for illegal parking.
n|der|Streit|Streitigkeiten|argument, quarrel|Sie hatten Streit wegen des Geldes.|They had an argument about money.
n|die|Stelle|Stellen|job, position; place|An deiner Stelle würde ich das nicht machen.|If I were you, I wouldn't do that.
n|die|Tätigkeit|Tätigkeiten|activity, job|Welche Tätigkeiten gehören zu Ihrem Job?|What tasks does your job involve?
n|die|Tatsache|Tatsachen|fact|Das ist eine Tatsache.|That's a fact.
n|der|Umgang||dealing with, handling|Der Umgang mit Stress ist nicht leicht.|Dealing with stress isn't easy.
n|die|Umgebung|Umgebungen|surroundings, area|In der Umgebung gibt es viele Seen.|There are many lakes in the area.
n|die|Umwelt||environment|Wir müssen die Umwelt schützen.|We have to protect the environment.
n|der|Unfall|Unfälle|accident|Auf der Autobahn gab es einen Unfall.|There was an accident on the motorway.
n|die|Unterhaltung|Unterhaltungen|conversation; entertainment|Wir hatten eine nette Unterhaltung.|We had a nice conversation.
n|die|Unterkunft|Unterkünfte|accommodation|Wir suchen noch eine Unterkunft für die Reise.|We're still looking for somewhere to stay on the trip.
n|die|Unterstützung|Unterstützungen|support|Danke für eure Unterstützung!|Thanks for your support!
n|die|Ursache|Ursachen|cause|Die Ursache des Feuers ist noch unklar.|The cause of the fire is still unclear.
n|das|Urteil|Urteile|verdict, judgement|Das Gericht hat sein Urteil gesprochen.|The court has reached its verdict.
n|die|Verantwortung|Verantwortungen|responsibility|Du musst Verantwortung übernehmen.|You have to take responsibility.
n|die|Verbindung|Verbindungen|connection|Die Verbindung ist schlecht, ich höre dich kaum.|The connection is bad, I can barely hear you.
n|der|Verein|Vereine|club, association|Er spielt Fußball in einem Verein.|He plays football for a club.
n|die|Verspätung|Verspätungen|delay|Der Zug hat 20 Minuten Verspätung.|The train is 20 minutes late.
n|der|Vertrag|Verträge|contract|Hast du den Vertrag schon unterschrieben?|Have you signed the contract yet?
n|das|Vertrauen||trust|Vertrauen muss man sich verdienen.|Trust has to be earned.
n|der|Vorschlag|Vorschläge|suggestion|Hast du einen besseren Vorschlag?|Do you have a better suggestion?
n|die|Voraussetzung|Voraussetzungen|prerequisite, requirement|Deutschkenntnisse sind Voraussetzung für die Stelle.|German is a requirement for the job.
n|der|Vorteil|Vorteile|advantage|Der Vorteil ist, dass es billig ist.|The advantage is that it's cheap.
n|das|Vorurteil|Vorurteile|prejudice|Man sollte keine Vorurteile haben.|You shouldn't be prejudiced.
n|die|Wahl|Wahlen|choice; election|Du hast keine andere Wahl.|You have no other choice.
n|die|Wahrheit|Wahrheiten|truth|Sag mir die Wahrheit!|Tell me the truth!
n|die|Werbung|Werbungen|advertising|Im Fernsehen gibt es zu viel Werbung.|There's too much advertising on TV.
n|der|Wert|Werte|value|Ich lege großen Wert auf Pünktlichkeit.|Punctuality matters a lot to me.
n|die|Wirkung|Wirkungen|effect|Das Medikament zeigt schon Wirkung.|The medicine is already taking effect.
n|die|Wirtschaft|Wirtschaften|economy|Die Wirtschaft wächst wieder.|The economy is growing again.
n|das|Wissen||knowledge|Wissen ist Macht.|Knowledge is power.
n|der|Wunsch|Wünsche|wish|Hast du einen Wunsch zum Geburtstag?|Is there anything you'd like for your birthday?
n|der|Zeitpunkt|Zeitpunkte|point in time, moment|Das ist kein guter Zeitpunkt.|This isn't a good time.
n|der|Zufall|Zufälle|coincidence, chance|Was für ein Zufall!|What a coincidence!
n|die|Zukunft||future|In Zukunft bin ich pünktlicher.|In future I'll be more punctual.
n|die|Zusammenarbeit||cooperation|Vielen Dank für die gute Zusammenarbeit.|Thank you for the good cooperation.
n|der|Zustand|Zustände|condition, state|Das Auto ist in gutem Zustand.|The car is in good condition.
n|der|Zweifel|Zweifel|doubt|Ohne Zweifel ist sie die Beste.|She's undoubtedly the best.
n|der|Zweck|Zwecke|purpose|Das hat keinen Zweck.|There's no point.
n|der|Abschied|Abschiede|farewell, goodbye|Der Abschied fiel uns schwer.|Saying goodbye was hard for us.
n|der|Abfall|Abfälle|waste, rubbish|Bitte wirf den Abfall in die richtige Tonne.|Please put the rubbish in the right bin.
n|die|Ampel|Ampeln|traffic light|Fahr nicht über die rote Ampel!|Don't run the red light!
n|der|Anfänger|Anfänger|beginner|Ich bin noch Anfänger.|I'm still a beginner.
n|der|Anhang|Anhänge|attachment; appendix|Die Datei finden Sie im Anhang.|You'll find the file attached.
n|die|Anleitung|Anleitungen|instructions|Lies zuerst die Anleitung.|Read the instructions first.
n|der|Anruf|Anrufe|phone call|Danke für deinen Anruf.|Thanks for your call.
n|die|Anzahl||number, quantity|Die Anzahl der Teilnehmer ist begrenzt.|The number of participants is limited.
n|der|Arbeitgeber|Arbeitgeber|employer|Mein Arbeitgeber zahlt die Fortbildung.|My employer is paying for the training.
n|der|Aufenthalt|Aufenthalte|stay|Wir wünschen Ihnen einen angenehmen Aufenthalt.|We wish you a pleasant stay.
n|der|Aufzug|Aufzüge|lift, elevator|Der Aufzug ist leider kaputt.|Unfortunately the lift is broken.
n|die|Ausnahme|Ausnahmen|exception|Keine Regel ohne Ausnahme.|There's an exception to every rule.
n|die|Aussprache|Aussprachen|pronunciation|Deine Aussprache ist sehr gut.|Your pronunciation is very good.
n|die|Ausstellung|Ausstellungen|exhibition|Die Ausstellung im Museum ist sehenswert.|The exhibition at the museum is worth seeing.
n|der|Ausweis|Ausweise|ID card|Kann ich bitte Ihren Ausweis sehen?|May I see your ID, please?
n|die|Bäckerei|Bäckereien|bakery|Die Bäckerei an der Ecke hat die besten Brezeln.|The bakery on the corner has the best pretzels.
n|die|Behörde|Behörden|authority, government office|Du musst dich bei der Behörde anmelden.|You have to register with the authorities.
n|die|Bescheinigung|Bescheinigungen|certificate, written confirmation|Ich brauche eine Bescheinigung vom Arzt.|I need a doctor's note.
n|der|Besuch|Besuche|visit; visitors|Wir bekommen heute Besuch.|We're having visitors today.
n|der|Bewohner|Bewohner|resident, inhabitant|Die Bewohner des Hauses sind sehr freundlich.|The people who live in the building are very friendly.
n|die|Bibliothek|Bibliotheken|library|Ich lerne oft in der Bibliothek.|I often study in the library.
n|das|Bundesland|Bundesländer|federal state|Deutschland hat 16 Bundesländer.|Germany has 16 federal states.
n|der|Bürger|Bürger|citizen|Die Bürger dürfen mitentscheiden.|The citizens get a say.
n|das|Denkmal|Denkmäler|monument|In der Altstadt gibt es viele Denkmäler.|There are many monuments in the old town.
n|der|Dieb|Diebe|thief|Der Dieb wurde schnell gefasst.|The thief was caught quickly.
n|der|Durchschnitt|Durchschnitte|average|Im Durchschnitt schlafe ich sieben Stunden.|On average I sleep seven hours.
n|die|Ehe|Ehen|marriage|Sie führen eine glückliche Ehe.|They have a happy marriage.
n|der|Eingang|Eingänge|entrance|Wir treffen uns am Eingang.|Let's meet at the entrance.
n|das|Einkommen|Einkommen|income|Das Einkommen reicht kaum für die Miete.|The income barely covers the rent.
n|der|Empfang|Empfänge|reception|Bitte melden Sie sich am Empfang.|Please report to reception.
n|die|Ermäßigung|Ermäßigungen|discount, reduction|Studenten bekommen eine Ermäßigung.|Students get a discount.
n|das|Fach|Fächer|school subject; compartment|Mein Lieblingsfach war Geschichte.|My favourite subject was history.
n|das|Fahrzeug|Fahrzeuge|vehicle|Bitte stellen Sie Ihr Fahrzeug hier ab.|Please leave your vehicle here.
n|der|Flohmarkt|Flohmärkte|flea market|Am Samstag gehe ich auf den Flohmarkt.|On Saturday I'm going to the flea market.
n|das|Formular|Formulare|form (to fill in)|Bitte füllen Sie dieses Formular aus.|Please fill in this form.
n|die|Fortbildung|Fortbildungen|further training|Nächste Woche habe ich eine Fortbildung.|Next week I'm on a training course.
n|der|Führerschein|Führerscheine|driving licence|Ich habe den Führerschein mit 18 gemacht.|I got my driving licence at 18.
n|der|Gast|Gäste|guest|Wir haben heute Abend Gäste.|We have guests this evening.
n|das|Gebäude|Gebäude|building|Das Gebäude ist über hundert Jahre alt.|The building is over a hundred years old.
n|die|Geburt|Geburten|birth|Herzlichen Glückwunsch zur Geburt eures Sohnes!|Congratulations on the birth of your son!
n|das|Gericht|Gerichte|dish; court|Das ist ein typisches Gericht aus Bayern.|This is a typical Bavarian dish.
n|das|Geschäft|Geschäfte|shop; business|Die Geschäfte schließen um 20 Uhr.|The shops close at 8 p.m.
n|das|Gespräch|Gespräche|conversation, talk|Ich habe morgen ein Gespräch mit meiner Chefin.|I have a meeting with my boss tomorrow.
n|das|Getränk|Getränke|drink|Möchten Sie etwas zu trinken? Wir haben viele Getränke.|Would you like something to drink? We have lots of drinks.
n|die|Grenze|Grenzen|border; limit|Alles hat seine Grenzen.|Everything has its limits.
n|die|Haltestelle|Haltestellen|(bus or tram) stop|An der nächsten Haltestelle müssen wir aussteigen.|We need to get off at the next stop.
n|der|Haushalt|Haushalte|household; housework|Wir teilen uns die Arbeit im Haushalt.|We share the housework.
n|die|Heimat|Heimaten|home, homeland|München ist meine zweite Heimat geworden.|Munich has become my second home.
n|die|Hochzeit|Hochzeiten|wedding|Wir sind zu einer Hochzeit eingeladen.|We've been invited to a wedding.
n|die|Kasse|Kassen|till, checkout|Bitte zahlen Sie an der Kasse.|Please pay at the till.
n|der|Kollege|Kollegen|colleague|Mein Kollege ist heute krank.|My colleague is ill today.
n|die|Krankenkasse|Krankenkassen|health insurance fund|Die Krankenkasse übernimmt die Kosten.|The health insurance covers the costs.
n|der|Krieg|Kriege|war|Mein Großvater hat den Krieg erlebt.|My grandfather lived through the war.
n|der|Lebenslauf|Lebensläufe|CV, résumé|Schicken Sie uns bitte Ihren Lebenslauf.|Please send us your CV.
n|das|Lebensmittel|Lebensmittel|food (usually plural: groceries)|Ich muss noch Lebensmittel einkaufen.|I still need to buy groceries.
n|die|Lieferung|Lieferungen|delivery|Die Lieferung kommt morgen.|The delivery is coming tomorrow.
n|der|Lohn|Löhne|wage|Die Löhne sind gestiegen.|Wages have gone up.
n|die|Mahlzeit|Mahlzeiten|meal|Ich esse drei Mahlzeiten am Tag.|I eat three meals a day.
n|das|Mitglied|Mitglieder|member|Ich bin Mitglied im Sportverein.|I'm a member of the sports club.
n|der|Müll||rubbish, trash|Kannst du den Müll rausbringen?|Can you take the rubbish out?
n|der|Nachbar|Nachbarn|neighbour|Unsere Nachbarn sind sehr nett.|Our neighbours are very nice.
n|die|Notaufnahme|Notaufnahmen|A&E, emergency room|Er musste in die Notaufnahme.|He had to go to A&E.
n|die|Öffnungszeit|Öffnungszeiten|opening hours (usually plural)|Wie sind die Öffnungszeiten?|What are the opening hours?
n|die|Packung|Packungen|packet, pack|Kauf bitte eine Packung Kaffee.|Please buy a packet of coffee.
n|die|Pause|Pausen|break|Lass uns eine kurze Pause machen.|Let's take a short break.
n|das|Personal||staff|Das Personal war sehr freundlich.|The staff were very friendly.
n|die|Pflanze|Pflanzen|plant|Vergiss nicht, die Pflanzen zu gießen.|Don't forget to water the plants.
n|der|Platz|Plätze|seat; space; square|Ist dieser Platz noch frei?|Is this seat free?
n|der|Preis|Preise|price; prize|Die Preise sind gestiegen.|Prices have gone up.
n|die|Quittung|Quittungen|receipt|Kann ich bitte eine Quittung haben?|Could I have a receipt, please?
n|der|Rabatt|Rabatte|discount|Bekomme ich einen Rabatt?|Do I get a discount?
n|der|Rand|Ränder|edge|Wir wohnen am Rand der Stadt.|We live on the edge of town.
n|der|Ratschlag|Ratschläge|piece of advice|Danke für den Ratschlag.|Thanks for the advice.
n|der|Rentner|Rentner|pensioner|Mein Opa ist seit zwei Jahren Rentner.|My grandpa has been retired for two years.
n|die|Reparatur|Reparaturen|repair|Die Reparatur dauert eine Woche.|The repair will take a week.
n|der|Rücken|Rücken|back|Mir tut der Rücken weh.|My back hurts.
n|der|Schalter|Schalter|counter; switch|Fahrkarten gibt es am Schalter.|Tickets are sold at the counter.
n|das|Schild|Schilder|sign|Hast du das Schild nicht gesehen?|Didn't you see the sign?
n|der|Schlüssel|Schlüssel|key|Wo ist mein Schlüssel?|Where's my key?
n|der|Schmerz|Schmerzen|pain|Ich habe Schmerzen im Knie.|I have a pain in my knee.
n|die|Sendung|Sendungen|programme; shipment|Die Sendung läuft jeden Sonntag.|The programme is on every Sunday.
n|die|Steuer|Steuern|tax|Wir zahlen hohe Steuern.|We pay high taxes.
n|der|Strom||electricity; current|Der Strom ist teurer geworden.|Electricity has got more expensive.
n|der|Stoff|Stoffe|material, fabric|Aus welchem Stoff ist das Kleid?|What material is the dress made of?
n|der|Teilnehmer|Teilnehmer|participant|Der Kurs hat zwölf Teilnehmer.|The course has twelve participants.
n|die|Tüte|Tüten|bag (plastic or paper)|Brauchen Sie eine Tüte?|Do you need a bag?
n|die|Überraschung|Überraschungen|surprise|Was für eine schöne Überraschung!|What a lovely surprise!
n|die|Überstunde|Überstunden|hour of overtime (usually plural)|Diese Woche habe ich viele Überstunden gemacht.|I've done a lot of overtime this week.
n|die|Umleitung|Umleitungen|diversion, detour|Wegen der Baustelle gibt es eine Umleitung.|There's a diversion because of the roadworks.
n|die|Unterschrift|Unterschriften|signature|Hier fehlt noch Ihre Unterschrift.|Your signature is still missing here.
n|der|Urlaub|Urlaube|holiday, vacation|Wir fahren im Sommer in den Urlaub.|We're going on holiday in the summer.
n|die|Verabredung|Verabredungen|date, arrangement to meet|Ich habe heute Abend eine Verabredung.|I've got a date this evening.
n|der|Verkehr||traffic|Um diese Zeit ist viel Verkehr.|There's a lot of traffic at this time of day.
n|der|Vermieter|Vermieter|landlord|Der Vermieter will die Miete erhöhen.|The landlord wants to raise the rent.
n|die|Versicherung|Versicherungen|insurance|Die Versicherung zahlt den Schaden.|The insurance pays for the damage.
n|der|Vorname|Vornamen|first name|Wie ist Ihr Vorname?|What's your first name?
n|die|Vorstellung|Vorstellungen|idea; performance; introduction|Ich habe keine Vorstellung, wie das geht.|I have no idea how that works.
n|die|Ware|Waren|goods, product|Die Ware wird morgen geliefert.|The goods will be delivered tomorrow.
n|die|Wäsche||laundry|Ich muss noch Wäsche waschen.|I still need to do the laundry.
n|der|Wettbewerb|Wettbewerbe|competition, contest|Sie hat den Wettbewerb gewonnen.|She won the competition.
n|die|Zeitschrift|Zeitschriften|magazine|Ich lese gern Zeitschriften über Reisen.|I like reading travel magazines.
n|das|Zeugnis|Zeugnisse|school report; certificate; reference|Sie hat ein sehr gutes Zeugnis bekommen.|She got a very good report.
n|der|Zoll|Zölle|customs; duty|Am Flughafen mussten wir durch den Zoll.|At the airport we had to go through customs.
n|der|Zuschauer|Zuschauer|spectator, viewer|Das Spiel hatte 50.000 Zuschauer.|The match had 50,000 spectators.
"""#
}
