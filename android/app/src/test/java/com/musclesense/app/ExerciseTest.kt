package com.musclesense.app

import org.junit.Assert.assertEquals
import org.junit.Test

class ExerciseTest {
    private val pushUp = Exercise(
        id = "push-up", name = "俯卧撑", region = "胸部", muscle = "胸大肌", equipment = "徒手",
        secondary = "肱三头肌", primaryIds = listOf(23, 24), secondaryIds = listOf(57, 58),
        cue = "", steps = emptyList(), mistake = "", source = "", sourceName = "",
    )
    private val row = pushUp.copy(
        id = "bent-over-row", name = "杠铃俯身划船", region = "背部", muscle = "背阔肌", equipment = "杠铃",
        secondary = "肱二头肌", primaryIds = listOf(31), secondaryIds = listOf(53, 54),
    )
    private val exercises = listOf(pushUp, row)

    @Test
    fun equipmentSplitsComboAndCountsEachExerciseOnce() {
        val press = pushUp.copy(name = "平板哑铃卧推", equipment = "哑铃、平卧推凳")
        val fly = press.copy(name = "哑铃飞鸟", equipment = "哑铃、 平卧推凳、哑铃")
        val all = exercises + press + fly
        assertEquals(mapOf("徒手" to 1, "杠铃" to 1, "哑铃" to 2, "平卧推凳" to 2), all.equipmentCounts())
        assertEquals(listOf(press, fly), all.matching("", null, equipment = "哑铃"))
        assertEquals(listOf(press, fly), all.matching("", null, equipment = "平卧推凳"))
        assertEquals(emptyList<Exercise>(), all.matching("", null, equipment = "卧推凳"))
    }

    @Test
    fun equipmentCombinesWithRegionSearchAndMuscleFilter() {
        val press = pushUp.copy(name = "平板哑铃卧推", equipment = "哑铃、平卧推凳")
        val all = exercises + press
        val muscles = listOf(Muscle(23, "胸大肌锁骨部", "clavicular"))
        assertEquals(listOf(press), all.matching("锁骨部", "胸部", muscles, "哑铃"))
        assertEquals(listOf(press), all.matching("卧推", "胸部", equipment = "平卧推凳"))
        assertEquals(emptyList<Exercise>(), all.matching("卧推", "背部", equipment = "平卧推凳"))
        assertEquals(listOf(pushUp, press), all.matching("", "胸部", equipment = null))
    }

    @Test
    fun thumbnailFileUsesExerciseAndActiveBody() {
        assertEquals("preview-push-up-female.png", pushUp.previewFile(BodyModel.Female))
        assertEquals("preview-bent-over-row-male.png", row.previewFile(BodyModel.Male))
    }

    @Test
    fun keywordIncludesAssistAndConstituentMuscles() {
        val muscles = listOf(Muscle(53, "肱二头肌长头", "biceps_brachii_long"))
        assertEquals(listOf(row), exercises.matching("长头", null, muscles))
        assertEquals(listOf(pushUp), exercises.matching("肱三头肌", null))
        assertEquals(emptyList<Exercise>(), exercises.matching("长头", "胸部", muscles))
    }

    @Test
    fun atlasLinksPrimaryAndSupportingRoles() {
        assertEquals(listOf(pushUp), exercises.filter { it.involves(23) })
        assertEquals(listOf(row), exercises.filter { it.involves(54) })
        assertEquals(emptyList<Exercise>(), exercises.filter { it.involves(0) })
    }

    @Test
    fun mediaFilesMatchPersistedModelAndFallback() {
        assertEquals(BodyModel.Male, BodyModel.fromId(null))
        assertEquals(BodyModel.Male, BodyModel.fromId("unknown"))
        val model = BodyModel.fromId("female")
        assertEquals("push-up-female.msa", pushUp.motionFile(model))
        assertEquals("atlas-female.bin", model.atlasFile)
        assertEquals("atlas-male.bin", BodyModel.Male.atlasFile)
    }

    @Test
    fun blankQueryReturnsAllExercisesInContentOrder() {
        assertEquals(exercises, exercises.matching("  ", null))
    }

    @Test
    fun keywordMatchesNameMuscleEquipmentAndRegion() {
        for (query in listOf(" 俯卧 ", "大肌", "徒手", "胸部")) {
            assertEquals(listOf(pushUp), exercises.matching(query, null))
        }
    }

    @Test
    fun keywordMustMatchWithinSelectedRegion() {
        assertEquals(listOf(row), exercises.matching("", "背部"))
        assertEquals(listOf(row), exercises.matching("杠铃", "背部"))
        assertEquals(emptyList<Exercise>(), exercises.matching("杠铃", "胸部"))
    }

    @Test
    fun gearAliasesAndCombinationSearch() {
        val machine = row.copy(equipmentKeywords = listOf("低位划船机", "Seated Cable Row"))
        val all = listOf(pushUp, machine)
        assertEquals(listOf(machine), all.matching("  cable-row  ", "背部"))
        assertEquals(listOf(machine), all.matching("SeatedCable", null))
        assertEquals(emptyList<Exercise>(), all.matching("Cable", "胸部"))
        assertEquals(emptyList<Exercise>(), all.matching("Cable", null, equipment = "徒手"))
    }

    @Test
    fun standaloneGearIsSearchableWithoutLessons() {
        val station = Gear(
            id = "ab-wheel", name = "健腹轮", category = "臀腿核心", muscles = "腹直肌",
            aliases = listOf("Ab Roller", "腹肌轮"), exercises = emptyList(),
            setup = "", tip = "", source = "", dimensions = listOf(421, 247, 241),
        )
        for (term in listOf("  abroller ", "腹肌轮", "腹直肌", "核心", "AB_Wheel", "")) {
            assertEquals(true, station.includes(term))
        }
        assertEquals(false, station.includes("大腿"))
    }
}
