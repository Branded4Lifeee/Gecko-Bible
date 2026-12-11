<script lang="ts">
  // The Study tab (lib/study/study_home.dart): every way of digging deeper.
  let { open, country = null }: { open: (view: string) => void; country?: string | null } = $props();
  const uk = $derived(!!country && ['GB', 'UK', 'GG', 'JE', 'IM'].includes(country.toUpperCase()));

  const ITEMS: [string, string, string][] = [
    ['compare', 'Side by side', 'One story as different books tell it'],
    ['retold', 'Told again', 'Stories told twice, or retold by Josephus'],
    ['paths', 'Study paths', 'Guided studies, a step at a time'],
    ['memory', 'Learn by heart', 'Keep verses in your memory'],
    ['connect', 'Connections', 'Follow how one verse leads to another'],
    ['connections', 'Every connection', 'All the links between verses, at once'],
    ['kinds', 'Browse by kind', 'Parables, miracles, prayers and promises'],
    ['feasts', 'Feasts and seasons', 'Church and Jewish feasts, with readings'],
    ['guides', 'Book guides', 'Who wrote each book, and what to look for'],
    ['quotes', 'The Old Testament in the New', 'Where the New Testament uses the old words'],
    ['charts', 'Charts and family trees', 'Kings, journeys, feasts and who came from whom'],
    ['variants', 'Where the copies differ', 'What the oldest manuscripts leave out'],
    ['learn', 'Learn Hebrew and Greek', 'The letters, then the words you will meet most'],
    ['dictionary', 'Dictionary', 'People, places and words'],
    ['topics', 'Topics', 'Every verse on a subject'],
    ['articles', 'Themes and people', 'Study Bible articles to read'],
    ['sermons', 'Sermon notes', 'Notes for a sermon or study, with verses opened out'],
    ['journal', 'Prayer journal', 'What you pray for, with verses and answered days'],
    ['recap', 'Your year', 'What you read, learned and wrote this year'],
    ['notebook', 'Your notes as a book', 'Highlights and notes to read, print or save as a PDF'],
    ['prayer', 'Daily prayer', 'Psalms, readings and the prayer book'],
    ['radio', 'Christian radio', 'Stations for worship, gospel, hymns and more'],
    ['aramaic', 'Aramaic', 'The words Jesus spoke, and to hear them'],
    ['maps', 'Maps', 'Where it happened'],
    ['timeline', 'Timeline', 'When the books were written'],
    ['guide', 'How are you?', 'Verses for what you are going through'],
  ];
</script>

<div class="pg">
  <h1>Study</h1>
  <nav aria-label="Study">
    {#each ITEMS.filter(([v]) => !(v === 'radio' && uk)) as [view, title, under], i (view)}
      <button class="row" style="--i: {i}" onclick={() => open(view)}><strong>{title}</strong><span>{under}</span></button>
    {/each}
  </nav>
</div>
