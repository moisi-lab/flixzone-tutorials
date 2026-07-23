async def _think_and_speak(self):
    """Stream LLM response, detect sentence boundaries, speak each one."""
    full_response = []
    sentence_buffer = ""

    async for event in self.llm.generate(self.messages):
        if event["type"] == "text":
            full_response.append(event["text"])
            sentence_buffer += event["text"]

            # Detect sentence boundary
            sentence, remainder = self._split_sentence(sentence_buffer)
            if sentence:
                sentence_buffer = remainder
                await self._speak(sentence)

        elif event["type"] == "tool_call":
            # Handle tool calls (same as v2)
            ...

    # Speak remaining buffer
    if sentence_buffer.strip():
        await self._speak(sentence_buffer.strip())
