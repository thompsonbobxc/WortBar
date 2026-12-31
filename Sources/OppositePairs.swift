/// Common German opposites as taught in A1–B2 textbooks. Works in both directions.
/// One line each:  word:English | opposite:English, another opposite:English   (the best opposite first; nouns with article)
/// The Windows build exports this list too (Windows/build.sh), so edit it only here.
enum OppositePairs {
    static let text = """
    faul:lazy | fleißig:hard-working
    freundlich:friendly | unfreundlich:unfriendly, abweisend:dismissive
    nett:nice | gemein:mean, unfreundlich:unfriendly
    höflich:polite | unhöflich:impolite, frech:cheeky
    geizig:stingy | großzügig:generous
    sparsam:thrifty | verschwenderisch:wasteful
    pünktlich:punctual | unpünktlich:unpunctual
    ordentlich:tidy | unordentlich:untidy, chaotisch:chaotic
    ehrlich:honest | unehrlich:dishonest, verlogen:deceitful
    zuverlässig:reliable | unzuverlässig:unreliable
    geduldig:patient | ungeduldig:impatient
    mutig:brave | feige:cowardly, ängstlich:fearful
    schüchtern:shy | selbstbewusst:self-confident, aufgeschlossen:outgoing
    selbstbewusst:self-confident | unsicher:insecure, schüchtern:shy
    aufgeschlossen:open-minded | verschlossen:reserved
    offen:open | geschlossen:closed, verschlossen:reserved
    gesellig:sociable | ungesellig:unsociable, zurückgezogen:withdrawn
    kontaktfreudig:sociable | kontaktscheu:shy of contact
    bescheiden:modest | arrogant:arrogant, eingebildet:conceited
    arrogant:arrogant | bescheiden:modest
    klug:clever | dumm:stupid
    intelligent:intelligent | dumm:stupid
    gebildet:educated | ungebildet:uneducated
    fröhlich:cheerful | traurig:sad
    glücklich:happy | unglücklich:unhappy, traurig:sad
    lustig:funny | ernst:serious, traurig:sad
    humorvoll:humorous | humorlos:humourless, ernst:serious
    zufrieden:satisfied | unzufrieden:dissatisfied
    optimistisch:optimistic | pessimistisch:pessimistic
    ruhig:calm | unruhig:restless, laut:loud, nervös:nervous
    gelassen:relaxed | nervös:nervous, aufgeregt:excited
    entspannt:relaxed | gestresst:stressed, angespannt:tense
    aktiv:active | passiv:passive
    sportlich:sporty | unsportlich:unathletic
    tolerant:tolerant | intolerant:intolerant
    egoistisch:selfish | selbstlos:selfless, hilfsbereit:helpful
    hilfsbereit:helpful | egoistisch:selfish
    rücksichtsvoll:considerate | rücksichtslos:inconsiderate
    verantwortungsvoll:responsible | verantwortungslos:irresponsible
    sensibel:sensitive | unsensibel:insensitive, gefühllos:unfeeling
    treu:faithful | untreu:unfaithful
    streng:strict | nachsichtig:lenient, locker:easy-going
    vorsichtig:careful | unvorsichtig:careless, leichtsinnig:reckless
    neugierig:curious | desinteressiert:uninterested
    interessiert:interested | desinteressiert:uninterested
    kreativ:creative | einfallslos:unimaginative
    selbstständig:independent | unselbstständig:dependent
    unabhängig:independent | abhängig:dependent
    ehrgeizig:ambitious | antriebslos:unmotivated
    motiviert:motivated | unmotiviert:unmotivated
    sympathisch:likeable | unsympathisch:unpleasant
    beliebt:popular | unbeliebt:unpopular
    bekannt:known | unbekannt:unknown
    berühmt:famous | unbekannt:unknown
    warmherzig:warm-hearted | kaltherzig:cold-hearted
    herzlich:warm | kühl:cool, abweisend:dismissive
    gutmütig:good-natured | bösartig:malicious
    gut:good | schlecht:bad, böse:evil
    böse:evil | gut:good, lieb:kind
    lieb:kind | böse:evil
    groß:big | klein:small
    riesig:huge | winzig:tiny
    lang:long | kurz:short
    hoch:high | niedrig:low, tief:deep
    tief:deep | flach:shallow, hoch:high
    breit:wide | schmal:narrow
    weit:far | nah:near, eng:narrow
    eng:tight | weit:wide
    dick:thick | dünn:thin
    schlank:slim | dick:fat
    schwer:heavy | leicht:light
    schwierig:difficult | einfach:easy, leicht:easy
    einfach:simple | schwierig:difficult, kompliziert:complicated
    kompliziert:complicated | einfach:simple, unkompliziert:uncomplicated
    stark:strong | schwach:weak
    schnell:fast | langsam:slow
    alt:old | jung:young, neu:new
    neu:new | alt:old, gebraucht:used
    modern:modern | altmodisch:old-fashioned
    schön:beautiful | hässlich:ugly
    attraktiv:attractive | unattraktiv:unattractive
    gepflegt:well-groomed | ungepflegt:unkempt
    reich:rich | arm:poor
    teuer:expensive | billig:cheap, günstig:good value
    wertvoll:valuable | wertlos:worthless
    kostenlos:free of charge | kostenpflichtig:subject to a charge
    gesund:healthy | krank:ill, ungesund:unhealthy
    lebendig:alive | tot:dead
    müde:tired | wach:awake, munter:lively
    hungrig:hungry | satt:full
    nüchtern:sober | betrunken:drunk
    heiß:hot | kalt:cold
    warm:warm | kalt:cold, kühl:cool
    nass:wet | trocken:dry
    feucht:damp | trocken:dry
    hell:bright | dunkel:dark
    sonnig:sunny | bewölkt:cloudy
    bunt:colourful | einfarbig:single-coloured, grau:grey
    schwarz:black | weiß:white
    sauber:clean | schmutzig:dirty, dreckig:filthy
    voll:full | leer:empty
    laut:loud | leise:quiet
    hart:hard | weich:soft
    zäh:tough | zart:tender
    glatt:smooth | rau:rough, lockig:curly
    scharf:sharp | stumpf:blunt, mild:mild
    spitz:pointed | stumpf:blunt
    fest:solid | locker:loose, flüssig:liquid
    süß:sweet | sauer:sour, bitter:bitter
    salzig:salty | süß:sweet
    frisch:fresh | alt:stale, verdorben:spoiled
    roh:raw | gekocht:cooked
    lecker:tasty | ekelhaft:disgusting
    gerade:straight | krumm:crooked, schief:slanting
    rund:round | eckig:angular
    richtig:right | falsch:wrong
    wahr:true | falsch:false, unwahr:untrue
    echt:genuine | falsch:fake, künstlich:artificial
    natürlich:natural | künstlich:artificial, unnatürlich:unnatural
    möglich:possible | unmöglich:impossible
    wahrscheinlich:probable | unwahrscheinlich:improbable
    wichtig:important | unwichtig:unimportant
    nötig:necessary | unnötig:unnecessary
    notwendig:necessary | überflüssig:superfluous
    nützlich:useful | nutzlos:useless
    sinnvoll:sensible | sinnlos:pointless
    praktisch:practical | unpraktisch:impractical, theoretisch:theoretical
    bequem:comfortable | unbequem:uncomfortable
    gemütlich:cosy | ungemütlich:uncomfortable
    angenehm:pleasant | unangenehm:unpleasant
    interessant:interesting | langweilig:boring, uninteressant:uninteresting
    spannend:exciting | langweilig:boring
    abwechslungsreich:varied | eintönig:monotonous
    gefährlich:dangerous | ungefährlich:harmless, sicher:safe
    sicher:safe | unsicher:unsafe, gefährlich:dangerous
    harmlos:harmless | gefährlich:dangerous
    erfolgreich:successful | erfolglos:unsuccessful
    positiv:positive | negativ:negative
    normal:normal | ungewöhnlich:unusual, verrückt:crazy
    gewöhnlich:ordinary | außergewöhnlich:extraordinary, ungewöhnlich:unusual
    üblich:usual | unüblich:unusual
    häufig:frequent | selten:rare
    regelmäßig:regular | unregelmäßig:irregular
    gleich:same | verschieden:different, unterschiedlich:different
    ähnlich:similar | verschieden:different, unähnlich:dissimilar
    gemeinsam:together | allein:alone, getrennt:separate
    verheiratet:married | ledig:single, geschieden:divorced
    öffentlich:public | privat:private
    staatlich:state-run | privat:private
    legal:legal | illegal:illegal
    erlaubt:allowed | verboten:forbidden
    schuldig:guilty | unschuldig:innocent
    gerecht:fair | ungerecht:unfair
    fair:fair | unfair:unfair
    freiwillig:voluntary | gezwungen:forced
    frei:free | besetzt:occupied, gefangen:captive
    deutlich:clear | undeutlich:unclear
    klar:clear | unklar:unclear
    genau:exact | ungenau:inexact
    konkret:concrete | abstrakt:abstract
    direkt:direct | indirekt:indirect
    vollständig:complete | unvollständig:incomplete
    ganz:whole | kaputt:broken, halb:half
    kaputt:broken | ganz:intact
    fertig:finished | unfertig:unfinished
    früh:early | spät:late
    dauerhaft:permanent | vorübergehend:temporary
    ewig:eternal | vergänglich:transitory
    städtisch:urban | ländlich:rural
    zentral:central | abgelegen:remote
    einheimisch:local | fremd:foreign
    fremd:strange | vertraut:familiar, bekannt:familiar
    arbeitslos:unemployed | berufstätig:employed
    männlich:male | weiblich:female
    reif:ripe | unreif:unripe
    maximal:maximum | minimal:minimum
    umweltfreundlich:eco-friendly | umweltschädlich:harmful to the environment
    oberflächlich:superficial | gründlich:thorough
    flexibel:flexible | unflexibel:inflexible, starr:rigid
    immer:always | nie:never
    niemals:never | immer:always
    oft:often | selten:rarely
    viel:much | wenig:little
    mehr:more | weniger:less
    alles:everything | nichts:nothing
    alle:all | keiner:no one
    jemand:someone | niemand:no one
    etwas:something | nichts:nothing
    oben:at the top | unten:at the bottom
    vorne:at the front | hinten:at the back
    links:left | rechts:right
    innen:inside | außen:outside
    drinnen:indoors | draußen:outdoors
    hier:here | dort:there
    überall:everywhere | nirgends:nowhere
    irgendwo:somewhere | nirgendwo:nowhere
    vorher:before | nachher:afterwards
    vorwärts:forwards | rückwärts:backwards
    zusammen:together | getrennt:separately, allein:alone
    leider:unfortunately | zum Glück:luckily
    vor:before | nach:after
    mit:with | ohne:without
    über:above | unter:below
    für:for | gegen:against
    ja:yes | nein:no
    öffnen:to open | schließen:to close
    aufmachen:to open | zumachen:to close
    anfangen:to begin | aufhören:to stop
    beginnen:to begin | enden:to end, aufhören:to stop
    starten:to start | beenden:to finish
    einschalten:to switch on | ausschalten:to switch off
    anmachen:to turn on | ausmachen:to turn off
    ankommen:to arrive | abfahren:to depart
    abfliegen:to take off | landen:to land
    kommen:to come | gehen:to go
    bleiben:to stay | gehen:to go
    einsteigen:to get on | aussteigen:to get off
    einatmen:to breathe in | ausatmen:to breathe out
    einpacken:to pack | auspacken:to unpack
    einziehen:to move in | ausziehen:to move out
    anziehen:to put on | ausziehen:to take off
    kaufen:to buy | verkaufen:to sell
    mieten:to rent | vermieten:to rent out
    geben:to give | nehmen:to take
    schicken:to send | bekommen:to receive
    bekommen:to get | geben:to give
    bringen:to bring | holen:to fetch
    fragen:to ask | antworten:to answer
    sprechen:to speak | schweigen:to be silent
    lachen:to laugh | weinen:to cry
    lieben:to love | hassen:to hate
    mögen:to like | hassen:to hate
    finden:to find | verlieren:to lose, suchen:to look for
    suchen:to look for | finden:to find
    gewinnen:to win | verlieren:to lose
    vergessen:to forget | sich erinnern:to remember
    einschlafen:to fall asleep | aufwachen:to wake up
    aufstehen:to get up | ins Bett gehen:to go to bed
    stehen:to stand | sitzen:to sit, liegen:to lie
    leben:to live | sterben:to die
    zunehmen:to gain weight | abnehmen:to lose weight
    steigen:to rise | sinken:to fall
    wachsen:to grow | schrumpfen:to shrink
    erhöhen:to increase | senken:to lower
    vergrößern:to enlarge | verkleinern:to reduce
    verbessern:to improve | verschlechtern:to make worse
    verlängern:to extend | verkürzen:to shorten
    beschleunigen:to speed up | bremsen:to brake
    erlauben:to allow | verbieten:to forbid
    zustimmen:to agree | ablehnen:to reject, widersprechen:to contradict
    annehmen:to accept | ablehnen:to reject
    zusagen:to accept | absagen:to cancel
    loben:to praise | tadeln:to reprimand, kritisieren:to criticise
    sparen:to save | ausgeben:to spend, verschwenden:to waste
    einzahlen:to pay in | abheben:to withdraw
    arbeiten:to work | faulenzen:to laze around, sich ausruhen:to rest
    einstellen:to hire | entlassen:to dismiss
    bestehen:to pass | durchfallen:to fail
    helfen:to help | schaden:to harm
    nützen:to be of use | schaden:to harm
    angreifen:to attack | verteidigen:to defend
    aufbauen:to build up | abbauen:to dismantle
    bauen:to build | zerstören:to destroy
    reparieren:to repair | kaputt machen:to break
    heiraten:to get married | sich scheiden lassen:to get divorced
    streiten:to argue | sich versöhnen:to make up
    versöhnen:to reconcile | entzweien:to divide
    vertrauen:to trust | misstrauen:to distrust
    lügen:to lie | die Wahrheit sagen:to tell the truth
    putzen:to clean | verschmutzen:to make dirty
    füllen:to fill | leeren:to empty
    drücken:to push | ziehen:to pull
    beladen:to load | entladen:to unload
    verbinden:to connect | trennen:to separate
    einladen:to invite | ausladen:to disinvite
    sich freuen:to be glad | sich ärgern:to be annoyed
    sich beeilen:to hurry | trödeln:to dawdle
    der Krieg:war | der Frieden:peace
    der Anfang:beginning | das Ende:end
    der Beginn:beginning | das Ende:end
    der Freund:friend | der Feind:enemy
    die Liebe:love | der Hass:hatred
    das Glück:luck | das Pech:bad luck, das Unglück:misfortune
    die Freude:joy | die Trauer:grief
    die Stärke:strength | die Schwäche:weakness
    der Vorteil:advantage | der Nachteil:disadvantage
    der Erfolg:success | der Misserfolg:failure
    der Gewinn:profit | der Verlust:loss
    der Sieg:victory | die Niederlage:defeat
    der Gewinner:winner | der Verlierer:loser
    die Frage:question | die Antwort:answer
    die Wahrheit:truth | die Lüge:lie
    das Leben:life | der Tod:death
    die Geburt:birth | der Tod:death
    die Jugend:youth | das Alter:old age
    die Gesundheit:health | die Krankheit:illness
    der Reichtum:wealth | die Armut:poverty
    der Fleiß:diligence | die Faulheit:laziness
    der Mut:courage | die Angst:fear, die Feigheit:cowardice
    das Vertrauen:trust | das Misstrauen:distrust
    die Hoffnung:hope | die Verzweiflung:despair
    die Freiheit:freedom | die Gefangenschaft:captivity
    die Sicherheit:safety | die Gefahr:danger, die Unsicherheit:insecurity
    die Ordnung:order | die Unordnung:mess, das Chaos:chaos
    die Ruhe:quiet | der Lärm:noise, die Unruhe:unrest
    die Arbeit:work | die Freizeit:free time
    die Theorie:theory | die Praxis:practice
    die Vergangenheit:past | die Zukunft:future
    der Tag:day | die Nacht:night
    der Morgen:morning | der Abend:evening
    der Sommer:summer | der Winter:winter
    der Himmel:heaven | die Hölle:hell
    die Hitze:heat | die Kälte:cold
    das Licht:light | die Dunkelheit:darkness
    die Stadt:town | das Land:countryside
    der Norden:north | der Süden:south
    der Osten:east | der Westen:west
    der Eingang:entrance | der Ausgang:exit
    die Einfahrt:driveway in | die Ausfahrt:exit
    die Ankunft:arrival | die Abfahrt:departure, der Abflug:departure by air
    die Hinfahrt:outward journey | die Rückfahrt:return journey
    der Käufer:buyer | der Verkäufer:seller
    der Mieter:tenant | der Vermieter:landlord
    der Arbeitgeber:employer | der Arbeitnehmer:employee
    die Einnahme:income | die Ausgabe:expense
    das Angebot:supply | die Nachfrage:demand
    die Mehrheit:majority | die Minderheit:minority
    das Maximum:maximum | das Minimum:minimum
    die Erlaubnis:permission | das Verbot:prohibition
    die Zustimmung:approval | die Ablehnung:rejection
    das Lob:praise | der Tadel:reprimand, die Kritik:criticism
    die Ursache:cause | die Wirkung:effect
    der Import:import | der Export:export
    der Optimist:optimist | der Pessimist:pessimist
    der Mann:man | die Frau:woman
    der Junge:boy | das Mädchen:girl
    der Erwachsene:adult | das Kind:child
    der Einheimische:local | der Fremde:stranger
    die Nähe:closeness | die Ferne:distance
    der Fortschritt:progress | der Rückschritt:step backwards
    der Aufstieg:rise | der Abstieg:decline
    """
}
