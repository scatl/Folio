package com.scatl.folio.catalog

import com.scatl.folio.repository.WorkRepository
import com.scatl.folio.repository.WorkTranslationRepository
import org.slf4j.LoggerFactory
import org.springframework.boot.ApplicationArguments
import org.springframework.boot.ApplicationRunner
import org.springframework.data.domain.PageRequest
import org.springframework.stereotype.Component

@Component
class TitlePinyinBackfill(
    private val works: WorkRepository,
    private val translations: WorkTranslationRepository,
) : ApplicationRunner {
    private val log = LoggerFactory.getLogger(javaClass)

    override fun run(args: ApplicationArguments) {
        var translated = 0
        while (true) {
            val batch = translations.findTop500ByTitlePinyinIsNull()
            if (batch.isEmpty()) break
            for (row in batch) {
                row.titlePinyin = TitlePinyin.compact(row.title)
            }
            translations.saveAll(batch)
            translated += batch.size
        }
        var titled = 0
        val page = PageRequest.of(0, 500)
        while (true) {
            val batch = works.findNeedingTitlePinyin(page)
            if (batch.isEmpty()) break
            for (work in batch) {
                if (work.originalTitlePinyin == null) {
                    work.originalTitlePinyin = TitlePinyin.compact(work.originalTitle)
                }
                if (work.collectionName != null && work.collectionNamePinyin == null) {
                    work.collectionNamePinyin = TitlePinyin.compact(work.collectionName)
                }
            }
            works.saveAll(batch)
            titled += batch.size
        }
        if (translated > 0 || titled > 0) {
            log.info("filled title pinyin translations={} works={}", translated, titled)
        }
    }
}
