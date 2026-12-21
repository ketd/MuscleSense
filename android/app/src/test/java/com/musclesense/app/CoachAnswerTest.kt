package com.musclesense.app

import org.junit.Assert.*
import org.junit.Test

class CoachAnswerTest {
    private val loop = "http://127.0.0.1:18089/v1/chat/completions"
    private fun valid(url:String,token:String="")=runCatching { CoachEndpoint(url,"coach",token) }.isSuccess
    @Test fun restrictEndpointsAndTokens() {
        listOf("http://example.org/v1","http://localhost.example.org/ai","https://user:token@abc.org/api",
            "https://example.org/api?token=1","https://x.io/path#e","http://127.0.0.1:65536/v1","file:///tmp/ai")
            .forEach { assertFalse(valid(it)) }
        assertTrue(valid(loop))
        assertFalse(valid(loop,"key"))
        assertFalse(valid("https://demo.example.test/api","a\nb"))
        assertTrue(valid("https://demo.example.test/api","session-only"))
    }
    @Test fun limitConversationAndContext() {
        val previous=List(6){ChatLine(if(it%2==0)"user" else "assistant","message "+it)}
        val payload=CoachModel.messages("hello","exercise","",previous)
        assertEquals(6,payload.size)
        assertEquals("system",payload.first().role)
        assertEquals("message 2",payload[1].text)
        assertEquals("exercise\n问题\nhello",payload.last().text)
        assertTrue(runCatching{CoachModel.checked("  ")}.isFailure)
    }
    @Test fun doNotDisplayUnverifiedTechnique() {
        val notes=TechniqueNotes("测试",listOf("第一条","第二条","第三条"))
        assertEquals("模型选取 · 动作库原文",notes.answer("2, 3","发力").label)
        assertTrue(notes.answer("2, 3","发力").text.contains("第一条"))
        for(s in listOf("4","0","1,2,99","1,2,3,4","1,任意文字","-1","")) {
            val reply=notes.answer(s,"动作")
            assertEquals("未找到可引用的要点",reply.label)
            assertFalse(reply.text.contains("任意文字"))
        }
    }
}
