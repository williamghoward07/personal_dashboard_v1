import PageContainer from '../components/PageContainer'
import PromptLibrary from '../components/widgets/prompts/PromptLibrary'
import PerplexityStore from '../components/widgets/perplexity/PerplexityStore'
import GstackCommandBank from '../components/widgets/research/GstackCommandBank'

export default function ResearchPage() {
  return (
    <PageContainer title="Research" subtitle="Prompt library, saved Perplexity chats and the gstack command bank." accent="pink">
      <PromptLibrary />
      <PerplexityStore />
      <GstackCommandBank />
    </PageContainer>
  )
}
