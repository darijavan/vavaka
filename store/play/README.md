# Google Play listing

Texts, images and form answers to enter in [Play Console](https://play.google.com/console).
Google Play has no Malagasy listing, so the listing is in French (default) and English, and both
say that the app is in Malagasy.

## Texts

Enter these under Grow users > Store presence > Main store listing. Google's limits are 30
characters for the name, 80 for the short description and 4,000 for the full description.

### French (fr-FR), default

App name:

```text
Vavaka Bahá’í : prières
```

Short description:

```text
Plus de 110 prières bahá’íes en malgache, hors connexion et avec des rappels.
```

Full description:

```text
Vavaka réunit plus de 110 prières bahá’íes en langue malgache, révélées par Bahá’u’lláh, le Báb et ‘Abdu’l-Bahá. Les prières et l’interface de l’application sont en malgache.

TROUVER UNE PRIÈRE
• 31 catégories : matin, soir, guérison, protection, unité, mariage, enfants, jeûne et bien d’autres
• Les prières obligatoires, la Tablette d’Ahmad, la Tablette du Feu et la longue prière de guérison
• Une recherche dans le texte complet des prières

LIRE CONFORTABLEMENT
• Une mise en page sobre, pensée pour la lecture
• Une taille de texte réglable
• Un thème clair ou sombre, ou celui de l’appareil
• Sur tablette, la liste et la prière côte à côte

RETROUVER SES PRIÈRES
• Enregistrez vos prières dans une liste à part
• Reprenez celles que vous avez lues récemment
• Partagez le texte d’une prière avec l’application de votre choix

PRIER RÉGULIÈREMENT
• Créez des rappels à l’heure et aux jours qui vous conviennent
• Associez une prière à un rappel pour l’ouvrir depuis la notification

Toutes les prières sont incluses dans l’application et se lisent sans connexion Internet. Vavaka ne demande aucun compte, n’affiche aucune publicité et ne collecte aucune donnée.

Vavaka est une application indépendante. Elle n’est pas une publication officielle de la communauté bahá’íe ni de ses institutions.
```

### English (en-US)

App name:

```text
Vavaka Bahá’í: Prayers
```

Short description:

```text
More than 110 Bahá’í prayers in Malagasy, to read offline, with reminders.
```

Full description:

```text
Vavaka brings together more than 110 Bahá’í prayers in the Malagasy language, revealed by Bahá’u’lláh, the Báb and ‘Abdu’l-Bahá. The prayers and the app’s interface are in Malagasy.

FIND A PRAYER
• 31 categories: morning, evening, healing, protection, unity, marriage, children, fasting and more
• The obligatory prayers, the Tablet of Ahmad, the Fire Tablet and the Long Healing Prayer
• Search through the full text of the prayers

READ COMFORTABLY
• A quiet layout made for reading
• Adjustable text size
• A light or dark theme, or the one your device uses
• On tablets, the list and the prayer side by side

KEEP YOUR PRAYERS CLOSE
• Save prayers to a list of their own
• Go back to the ones you read recently
• Share the text of a prayer with the app of your choice

PRAY REGULARLY
• Set reminders for the time and days that suit you
• Link a prayer to a reminder to open it from the notification

All the prayers are included in the app and can be read without an Internet connection. Vavaka needs no account, shows no ads and collects no data.

Vavaka is an independent app. It is not an official publication of the Bahá’í community or its institutions.
```

## Images

The images in [images](images) show the app's own screens. After a visible design change, run
`scripts/store_images.sh` to regenerate them, then upload them again. Use the `tablet-*` images for
both the 7-inch and the 10-inch tablet screenshots.

| File | Alt text (French) | Alt text (English) |
|---|---|---|
| `feature-graphic.jpg` | Le nom Vavaka Bahá’í à côté d’une étoile à neuf branches | The name Vavaka Bahá’í beside a nine-pointed star |
| `phone-1-categories.jpg` | Liste des catégories de prières | List of prayer categories |
| `phone-2-reader.jpg` | Une prière du matin ouverte en thème clair | A morning prayer open in the light theme |
| `phone-3-prayers.jpg` | Liste des prières de protection | List of prayers for protection |
| `phone-4-search.jpg` | Résultats d’une recherche dans les prières | Results of a search through the prayers |
| `phone-5-reminders.jpg` | Deux rappels de prière, le matin et le soir | Two prayer reminders, morning and evening |
| `phone-6-reader-dark.jpg` | La Tablette d’Ahmad en thème sombre | The Tablet of Ahmad in the dark theme |
| `tablet-1-reader.jpg` | Les catégories à côté d’une prière du matin | The categories beside a morning prayer |
| `tablet-2-prayers.jpg` | Les prières de protection à côté de celle qui est ouverte | The prayers for protection beside the open one |
| `tablet-3-saved.jpg` | Les prières enregistrées à côté de celle qui est ouverte | The saved prayers beside the open one |
| `tablet-4-reader-dark.jpg` | La Tablette d’Ahmad à côté des catégories, en thème sombre | The Tablet of Ahmad beside the categories, in the dark theme |

`icon-512.png` is the app icon.

## Store settings

- App or game: app. Category: Books and Reference. Price: free.
- Contact email: required, and shown publicly on the listing. **Still to choose.** The privacy policy
  sends people to it.
- Website: leave empty while vavaka.app is behind a login.

## App content

These answers describe the app as it is now. Review them when a change adds a network request, a
permission, an account or a third-party SDK.

| Form | Answer |
|---|---|
| Privacy policy | `https://github.com/darijavan/vavaka/blob/main/PRIVACY.md` |
| App access | All functionality is available without special access |
| Ads | No ads |
| Advertising ID | Not used |
| Content rating | Reference app. Answer no to violence, sexuality, language, drugs, gambling, user interaction, location sharing and purchases |
| Target audience | 13 and over. Including younger ages brings in the Families policy |
| Data safety | No user data collected or shared. Saved prayers, reminders and settings stay on the device, and sharing a prayer is the user's own action |
| Government, financial and health features | None |

Google also requires the privacy policy inside the app. It is in Settings (Fikirana > Politika momba
ny fiainana manokana), in a shorter Malagasy version. Change it and `PRIVACY.md` together.

## Getting to production

A personal developer account created after 13 November 2023 must first run a closed test with at
least 12 testers who stay opted in for 14 days in a row. It can then apply for production access
from the Play Console dashboard.
