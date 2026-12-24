// Convert only the token embedding table for Hexagon GET_ROWS.
#include "ggml.h"
#include "gguf.h"
#include <cstdio>
#include <filesystem>
#include <vector>

int main(int argc, char **argv) {
    if (argc != 3 || std::filesystem::exists(argv[2])) {
        std::fprintf(stderr, "Usage: x2-embedding source.gguf new-file.gguf\n");
        return 2;
    }
    ggml_context *data = nullptr;
    auto *source = gguf_init_from_file(argv[1], {false, &data});
    if (!source || !data) return 1;
    auto *file = gguf_init_empty();
    gguf_set_kv(file, source);
    auto *embedding = ggml_get_tensor(data, "token_embd.weight");
    if (!embedding || embedding->type != GGML_TYPE_Q3_K || !ggml_is_matrix(embedding)) return 1;
    int experts = 0;
    for (int64_t i = 0; i < gguf_get_n_tensors(source); ++i) {
        const char *name = gguf_get_tensor_name(source, i);
        auto *t = ggml_get_tensor(data, name);
        if (!t || !t->data) return 1;
        experts += t->type == GGML_TYPE_Q2_0;
        gguf_add_tensor(file, t);
    }
    if (experts != 48) return 1;
    const auto width = embedding->ne[0];
    const auto stride = ggml_row_size(GGML_TYPE_Q8_0, width);
    std::vector<unsigned char> packed(stride * embedding->ne[1]);
    const auto decode = ggml_get_type_traits(embedding->type)->to_float;
    const auto encode = ggml_get_type_traits(GGML_TYPE_Q8_0)->from_float_ref;
    #pragma omp parallel
    {
        std::vector<float> row(width);
        #pragma omp for
        for (int64_t i = 0; i < embedding->ne[1]; ++i) {
            decode(static_cast<const char *>(embedding->data) + i * embedding->nb[1], row.data(), width);
            encode(row.data(), packed.data() + i * stride, width);
        }
    }
    gguf_set_tensor_type(file, embedding->name, GGML_TYPE_Q8_0);
    gguf_set_tensor_data(file, embedding->name, packed.data());
    gguf_set_val_str(file, "x2.layout", "Q2_0 experts, Q8_0 embeddings, Q3_K attention and output");
    bool ok = gguf_write_to_file(file, argv[2], false);
    gguf_free(file);
    gguf_free(source);
    ggml_free(data);
    return ok ? 0 : 1;
}
