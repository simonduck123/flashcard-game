# Decks

A deck is one plain CSV file, so anyone can write one and share it.

```csv
# name: French Basics
# language: French
# author: your name
# description: The first words you need in France.
word,translation,example
bonjour,hello,"Bonjour, ça va ?"
merci,thank you,Merci beaucoup !
```

- Only `word` and `translation` are needed. A deck needs at least 8 words.
- `example` is a sentence that contains the word.
- `# gaps: on` turns on fill-the-gap questions built from the `example` sentences. It is off by
  default, because a blank like "My sister is ___" can often be filled by both answers. Turn it
  on only when each sentence fits just one word.
- `power` and `multiplier` are optional numbers and default to 1.
- The `# key: value` lines at the top are optional. Without them the deck is named after its file.
- Put a cell in double quotes if it contains a comma.
- Files that use semicolons or tabs, or have no header row (word first, translation second), also work.

In the game, open the Decks tab and choose Import to add a file or paste the text.
Copy CSV on any deck gives you its text to share.

## Folders

- `decks/` holds the decks that ship with the game (listed in `Scripts/game_data.gd`).
- `decks/community/` holds the sample decks behind the Library view. There is no server yet:
  `Scripts/community_library.gd` pretends to be one, and is the only file that needs to
  change when a real one exists.
- Decks a player imports or downloads are saved on their device in `user://decks`.
