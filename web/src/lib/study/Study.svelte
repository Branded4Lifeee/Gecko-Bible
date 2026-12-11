<script lang="ts">
  import { t, msg } from '../i18n/index.svelte';
  // The Study tab (lib/study/study_home.dart): every way of digging deeper.
  let { open, country = null }: { open: (view: string) => void; country?: string | null } = $props();
  const uk = $derived(!!country && ['GB', 'UK', 'GG', 'JE', 'IM'].includes(country.toUpperCase()));

  const ITEMS: [string, string, string][] = [
    ['compare', msg('Side by side'), msg('One story as different books tell it')],
    ['retold', msg('Told again'), msg('Stories told twice, or retold by Josephus')],
    ['paths', msg('Study paths'), msg('Guided studies, a step at a time')],
    ['memory', msg('Learn by heart'), msg('Keep verses in your memory')],
    ['connect', msg('Connections'), msg('Follow how one verse leads to another')],
    ['connections', msg('Every connection'), msg('All the links between verses, at once')],
    ['kinds', msg('Browse by kind'), msg('Parables, miracles, prayers and promises')],
    ['feasts', msg('Feasts and seasons'), msg('Church and Jewish feasts, with readings')],
    ['guides', msg('Book guides'), msg('Who wrote each book, and what to look for')],
    ['quotes', msg('The Old Testament in the New'), msg('Where the New Testament uses the old words')],
    ['charts', msg('Charts and family trees'), msg('Kings, journeys, feasts and who came from whom')],
    ['variants', msg('Where the copies differ'), msg('What the oldest manuscripts leave out')],
    ['learn', msg('Learn Hebrew and Greek'), msg('The letters, then the words you will meet most')],
    ['dictionary', msg('Dictionary'), msg('People, places and words')],
    ['topics', msg('Topics'), msg('Every verse on a subject')],
    ['articles', msg('Themes and people'), msg('Study Bible articles to read')],
    ['sermons', msg('Sermon notes'), msg('Notes for a sermon or study, with verses opened out')],
    ['journal', msg('Prayer journal'), msg('What you pray for, with verses and answered days')],
    ['recap', msg('Your year'), msg('What you read, learned and wrote this year')],
    ['notebook', msg('Your notes as a book'), msg('Highlights and notes to read, print or save as a PDF')],
    ['prayer', msg('Daily prayer'), msg('Psalms, readings and the prayer book')],
    ['radio', msg('Christian radio'), msg('Stations for worship, gospel, hymns and more')],
    ['aramaic', msg('Aramaic'), msg('The words Jesus spoke, and to hear them')],
    ['maps', msg('Maps'), msg('Where it happened')],
    ['timeline', msg('Timeline'), msg('When the books were written')],
    ['guide', msg('How are you?'), msg('Verses for what you are going through')],
  ];
</script>

<div class="pg">
  <h1>{t('Study')}</h1>
  <nav aria-label={t('Study')}>
    {#each ITEMS.filter(([v]) => !(v === 'radio' && uk)) as [view, title, under], i (view)}
      <button class="row" style="--i: {i}" onclick={() => open(view)}><strong>{t(title)}</strong><span>{t(under)}</span></button>
    {/each}
  </nav>
</div>
