# Përgjigjet gati: vlerësimi i moshës, etiketat e privatësisë (Apple) dhe Data safety (Google)

Këto përgjigje kopjohen te **App Store Connect** dhe **Google Play Console** kur të hapen llogaritë (shih `PUBLIKIMI.md`).
Bazohen te kodi i 5 dhjetorit 2026: `App/PrivacyInfo.xcprivacy`, migrimet në `Supabase/migrations/` dhe `Supabase/functions/bosko-ai`.
Nëse shtohet një e dhënë, leje ose shërbim i ri, përditëso këtë skedar në të njëjtin PR.

> Statusi: **përgatitur** (përgjigjet janë gati). **Jo ende e futur** në konsola, sepse mungojnë llogaritë Apple Developer dhe Google Play Console.

## Çfarë mbledh app-i në të vërtetë

| E dhëna | Ku ruhet | Pse | E detyrueshme? |
|---|---|---|---|
| Email-i | Supabase Auth, `app.profiles` | Hyrja, kodi me email, fshirja e llogarisë | Po |
| ID e përdoruesit (UUID) | Supabase | Lidh të dhënat me llogarinë | Po |
| Emri publik, username, avatari | `app.profiles` | Shokët, renditja, bisedat | Emri/username: po për nxënës; avatari: jo |
| Emri, klasa, nr. i Amzës, viti i lindjes | `app.roster` (i fut sekretaria) | Verifikimi i nxënësit të shkollës | Po për nxënësit (nga shkolla) |
| Mesazhet e bisedave | `app.messages` | Bisedat klasë / prind↔mësues / mësues↔nxënës | Jo |
| Foto dhe skedarë (dorëzime testesh, projekte) | Supabase Storage | Dorëzimi i detyrave dhe projekteve | Jo |
| Foto e ushtrimit dhe pyetja me zë për Bosko AI | Dërgohen te Groq / Gemini; nuk ruhen te ne (ruhen vetëm përgjigjet e raportuara, `app.ai_reports`) | Përgjigjja e AI-së, vetëm me lejen e dhënë te fleta e AI-së | Jo |
| Progresi, XP, sfida e ditës, dyluftimet, rezultatet e testeve | `app.player_xp`, `app.daily_answers`, `app.duels`, `app.attempts` | Funksionaliteti i shkollës dhe lojërave | Po (gjatë përdorimit) |
| Projektet dhe kontributet | `app.projects…` | Projektet | Jo |
| Ditari i klasës: prezenca, vonesat, detyrat, pjesëmarrja, baldhëzat, arsyetimi i prindit | `app.diary_entries` | Komunikimi i përditshëm shkollë–familje (jo regjistër zyrtar) | Po (e shënon mësuesi) |

**Nuk** ka: reklama, tracking, analitikë të palëve të treta, vendndodhje, kontakte, blerje, Face ID-ja mbetet në pajisje.
Gjithçka fshihet me «Fshi llogarinë» (në app dhe në `docs/fshi-llogarine.html`).

---

## 1. Apple: vlerësimi i moshës (App Store Connect → App Information → Age Rating)

| Pyetja | Përgjigjja |
|---|---|
| Parental Controls (kontroll prindëror brenda app-it) | **No** (prindi sheh progresin/bisedat e fëmijës, por s'është kontroll prindëror sipas Apple) |
| Age Assurance (verifikim moshe) | **No** (nxënësit verifikohen nga sekretaria, jo me moshë) |
| Unrestricted Web Access | **No** (vetëm lidhje te faqet tona të privatësisë) |
| User-Generated Content | **Yes**: username/emër publik, projekte, biseda; me filtër, «Blloko», «Raporto» dhe shqyrtim nga sekretaria |
| Messaging and Chat | **Yes**: bisedat e shkollës (klasa, prind↔mësues, mësues↔nxënës) |
| Advertising | **No** |
| AI chatbot / përmbajtje e krijuar nga AI (nëse pyetet) | **Yes**: Bosko AI, me leje paraprake dhe buton «Raporto përgjigjen» |
| Profanity or Crude Humor | None |
| Horror/Fear Themes | None |
| Alcohol, Tobacco, or Drug Use or References | None (kimia shkollore, pa referenca përdorimi) |
| Medical or Treatment Information | None (biologji shkollore, pa këshilla mjekësore) |
| Sexual Content or Nudity / Graphic Sexual Content | None |
| Cartoon or Fantasy Violence / Realistic Violence / Prolonged Graphic Violence | None |
| Guns or Other Weapons | None |
| Simulated Gambling / Gambling | None |
| Contests (me çmime) | **No**: renditja dhe dyluftimet s'kanë çmime |
| Loot boxes (nëse pyetet) | **No**: kutia e shpërblimit është falas, jep vetëm pamje avatari, pa blerje dhe pa rastësi me para |
| Made for Kids | **Mos e zgjidh** (kategoria «Kids» ndalon AI-në e palës së tretë) |

Vlerësimi që pritet: **13+**, për shkak të bisedave dhe përmbajtjes së përdoruesve. Apple e cakton vetë sipas përgjigjeve.

## 2. Apple: etiketat e privatësisë (App Store Connect → App Privacy)

- **Do you or your third-party partners collect data from this app?** Yes
- **Tracking:** asnjë lloj s'përdoret për tracking (No për çdo rresht).
- Për **çdo** lloj më poshtë: *Linked to the user*: **Yes** · *Used for tracking*: **No** · *Purpose*: **App Functionality**. Email-i dhe ID-ja janë edhe **Account Management** (nëse ofrohet si zgjedhje).

| Kategoria e Apple | Lloji | Shënim |
|---|---|---|
| Contact Info | **Name** | Emri publik; emri dhe mbiemri në regjistrin e shkollës |
| Contact Info | **Email Address** | Hyrja |
| User Content | **Emails or Text Messages** | Bisedat brenda app-it |
| User Content | **Photos or Videos** | Dorëzime/projekte; foto ushtrimi te Bosko AI |
| User Content | **Audio Data** | Pyetja me zë te Bosko AI |
| User Content | **Other User Content** | Projekte, username, pyetje te AI, raportime |
| Identifiers | **User ID** | UUID i llogarisë |
| Usage Data | **Product Interaction** | XP, progresi, sfida e ditës, dyluftimet, renditja |
| Other Data | **Other Data Types** | Viti i lindjes, klasa, nr. i Amzës (nga sekretaria); ditari i klasës (prezenca, detyrat, baldhëzat) |

Këto përputhen me `App/PrivacyInfo.xcprivacy` (EmailAddress, UserID, Name, PhotosorVideos, AudioData, EmailsOrTextMessages, OtherUserContent, ProductInteraction, OtherDataTypes; të gjitha AppFunctionality, pa tracking).

## 3. Google Play: Data safety (Play Console → App content → Data safety)

**Pyetjet e përgjithshme**
- Does your app collect or share any of the required user data types? **Yes**
- Is all of the user data collected by your app encrypted in transit? **Yes** (vetëm HTTPS)
- Do you provide a way for users to request that their data is deleted? **Yes**: në app dhe me URL (`…/fshi-llogarine.html`)
- Data **shared**: **No** për të gjitha (Supabase, Groq dhe Gemini janë *service providers* që përpunojnë në emrin tonë). Kujdes: shih vendimin për Gemini më poshtë.

| Kategoria e Google | Lloji | Collected | Optional? | Qëllimi |
|---|---|---|---|---|
| Personal info | Name | Yes | Required | App functionality, Account management |
| Personal info | Email address | Yes | Required | App functionality, Account management |
| Personal info | User IDs | Yes | Required | App functionality, Account management |
| Personal info | Other info (viti i lindjes, klasa, ditari i klasës: prezenca, detyrat, baldhëzat) | Yes | Required (nga shkolla) | App functionality |
| Messages | Other in-app messages | Yes | Optional | App functionality |
| Photos and videos | Photos | Yes | Optional | App functionality |
| Audio | Voice or sound recordings | Yes | Optional | App functionality |
| Files and docs | Files and docs | Yes | Optional | App functionality |
| App activity | App interactions | Yes | Required | App functionality |
| App activity | Other user-generated content | Yes | Optional | App functionality |

Jo: Location, Financial info, Health, Contacts, Calendar, Web browsing, App info and performance (s'ka crash/analitikë), Device IDs.

**Pyetësori i përmbajtjes (IARC), që jep moshën në Play:** Users can interact or exchange content: **Yes** · Shares user location: **No** · Digital purchases: **No** · Unrestricted internet: **No** · Gambling: **No** · Violence/sex/drugs/language: **No**.

## Vendime që mbeten (para dërgimit)

1. **Publiku i synuar:** 13+ (rekomandim) apo edhe nën 13? Nën 13 → Google «Families» dhe Apple kërkesa shtesë për AI dhe biseda.
2. **Gemini falas:** kushtet e planit falas të Gemini lejojnë që Google t'i përdorë të dhënat për përmirësim. Atëherë te Data safety s'është më thjesht «service provider». Rekomandim: përdor **vetëm Groq** për fotot/zërin, ose Gemini me pagesë. Deri atëherë, te Google shëno Photos/Audio si **Shared** me qëllim «App functionality».
3. **Llogaritë:** Apple Developer (99 USD/vit ose përjashtim për shkollat) dhe Google Play Console (25 USD një herë).
