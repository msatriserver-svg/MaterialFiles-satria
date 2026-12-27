/*
 * Copyright (c) 2018 Hai Zhang <dreaming.in.code.zh@gmail.com>
 * All Rights Reserved.
 */

package me.zhanghai.android.files.filelist

import android.os.AsyncTask
import android.os.Handler
import android.os.Looper
import java8.nio.file.DirectoryIteratorException
import java8.nio.file.Path
import me.zhanghai.android.files.file.FileItem
import me.zhanghai.android.files.file.loadFileItem
import me.zhanghai.android.files.provider.common.newDirectoryStream
import me.zhanghai.android.files.util.CloseableLiveData
import me.zhanghai.android.files.util.Failure
import me.zhanghai.android.files.util.Loading
import me.zhanghai.android.files.util.Stateful
import me.zhanghai.android.files.util.Success
import me.zhanghai.android.files.util.valueCompat
import java.io.IOException
import java.util.concurrent.ExecutorService
import java.util.concurrent.Future

class FileListLiveData(private val path: Path) : CloseableLiveData<Stateful<List<FileItem>>>() {
    private var future: Future<Unit>? = null

    private val observer: PathObserver

    @Volatile
    private var isChangedWhileInactive = false

    // Satria build: only used on the main thread. A superseded or closed load must not publish its
    // result: it was interrupted, so it would show an error although nothing went wrong.
    private val mainHandler = Handler(Looper.getMainLooper())
    private var generation = 0
    private var isLoading = false
    private var isChangedWhileLoading = false

    init {
        loadValue()
        observer = PathObserver(path) { onChangeObserved() }
    }

    fun loadValue() {
        future?.cancel(true)
        val loadGeneration = ++generation
        isLoading = true
        isChangedWhileLoading = false
        value = Loading(value?.value)
        future = (AsyncTask.THREAD_POOL_EXECUTOR as ExecutorService).submit<Unit> {
            val value = try {
                path.newDirectoryStream().use { directoryStream ->
                    val fileList = mutableListOf<FileItem>()
                    for (path in directoryStream) {
                        try {
                            fileList.add(path.loadFileItem())
                        } catch (e: DirectoryIteratorException) {
                            // TODO: Ignoring such a file can be misleading and we need to support
                            //  files without information.
                            e.printStackTrace()
                        } catch (e: IOException) {
                            e.printStackTrace()
                        }
                    }
                    Success(fileList as List<FileItem>)
                }
            } catch (e: Exception) {
                Failure(valueCompat.value, e)
            }
            mainHandler.post { onLoaded(loadGeneration, value) }
            Unit
        }
    }

    private fun onLoaded(loadGeneration: Int, value: Stateful<List<FileItem>>) {
        if (loadGeneration != generation) {
            return
        }
        isLoading = false
        this.value = value
        if (isChangedWhileLoading) {
            isChangedWhileLoading = false
            // Don't retry by ourselves after an error, the user can refresh.
            if (value is Success) {
                onChangeObserved()
            }
        }
    }

    private fun onChangeObserved() {
        if (isLoading) {
            // A file being uploaded changes all the time. Let the running load finish instead of
            // interrupting it every second, then load once more.
            isChangedWhileLoading = true
        } else if (hasActiveObservers()) {
            loadValue()
        } else {
            isChangedWhileInactive = true
        }
    }

    override fun onActive() {
        if (isChangedWhileInactive) {
            loadValue()
            isChangedWhileInactive = false
        }
    }

    override fun close() {
        observer.close()
        ++generation
        future?.cancel(true)
    }
}
